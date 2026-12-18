-- =============================================================================
-- 辰光 Agent 平台 — 数据库建表脚本
-- 目标：开发阶段 SQLite（sqlite3 chenguang.db < script.sql）
--       上线阶段 MySQL 8（类型/差异映射见《数据库设计说明书》第 7 节）
-- 依据：docs/prd/PROJECT_SPEC_V3.md + docs/design/plans/数据库设计-plan.md
-- 基线：alembic/versions/*.py 与 chenguang.db 现状（15 张业务表）
-- 说明：所有 DDL 均为 IF NOT EXISTS，可在已有库上重复执行；roles 的 3 个新增列
--       见文末「现有库升级」注释段（SQLite 不支持 ADD COLUMN IF NOT EXISTS）。
-- =============================================================================

PRAGMA foreign_keys = ON;

-- -----------------------------------------------------------------------------
-- 1. 模型供应商 / 模型
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS model_providers (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,      -- MySQL: BIGINT UNSIGNED AUTO_INCREMENT
    name         VARCHAR(100) NOT NULL,                  -- 供应商名称
    type         VARCHAR(50)  NOT NULL,                  -- openai/anthropic/aliyun/azure/local/custom
    status       VARCHAR(50)  NOT NULL,                  -- connected/disconnected/error
    endpoint     VARCHAR(500) NOT NULL,                  -- API 地址
    api_key      TEXT,                                   -- 密钥（生产环境应加密/走密钥管理）
    description  VARCHAR(500),
    created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS models (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    name            VARCHAR(100) NOT NULL,
    model_id        VARCHAR(100) NOT NULL,               -- 供应商侧模型标识
    provider_id     BIGINT NOT NULL,
    capabilities    VARCHAR(500),
    context_length  INTEGER NOT NULL,
    status          VARCHAR(50) NOT NULL,
    input_price     NUMERIC(10, 6) NOT NULL,
    output_price    NUMERIC(10, 6) NOT NULL,
    currency        VARCHAR(10) NOT NULL,
    is_default      INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1)),
    description     TEXT,
    created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (provider_id) REFERENCES model_providers (id) ON DELETE CASCADE
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_models_model_id ON models (model_id);
CREATE INDEX IF NOT EXISTS idx_models_provider_id ON models (provider_id);

-- -----------------------------------------------------------------------------
-- 2. Agent / 版本
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS agents (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    name            VARCHAR(200) NOT NULL,
    description     TEXT,
    type            VARCHAR(50) NOT NULL,
    status          VARCHAR(50) NOT NULL,
    model_id        BIGINT,                              -- 可空：模型删除后置 NULL
    config          TEXT,                                -- JSON 配置（MySQL: JSON）
    success_rate    NUMERIC(5, 2) NOT NULL,
    call_count_7d   INTEGER NOT NULL,
    version         VARCHAR(50) NOT NULL,
    created_by      VARCHAR(100),
    created_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (model_id) REFERENCES models (id) ON DELETE SET NULL
);
CREATE INDEX IF NOT EXISTS idx_agents_model_id ON agents (model_id);

CREATE TABLE IF NOT EXISTS agent_versions (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    agent_id     BIGINT NOT NULL,
    version      VARCHAR(50) NOT NULL,
    config       TEXT,                                   -- JSON 快照（MySQL: JSON）
    changelog    VARCHAR(500),
    is_current   INTEGER NOT NULL DEFAULT 0 CHECK (is_current IN (0, 1)),
    published_by VARCHAR(100),
    published_at DATETIME,
    created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (agent_id) REFERENCES agents (id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_agent_versions_agent_id ON agent_versions (agent_id);

-- -----------------------------------------------------------------------------
-- 3. Prompt / 版本
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS prompts (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    name         VARCHAR(200) NOT NULL,
    description  VARCHAR(500),
    category     VARCHAR(50) NOT NULL,
    tags         TEXT,                                   -- JSON 数组（MySQL: JSON）
    content      TEXT NOT NULL,
    variables    TEXT,                                   -- JSON 对象（MySQL: JSON）
    version      VARCHAR(50) NOT NULL,
    status       VARCHAR(50) NOT NULL,                   -- draft/published
    created_by   VARCHAR(100),
    created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS prompt_versions (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    prompt_id    BIGINT NOT NULL,
    version      VARCHAR(50) NOT NULL,
    content      TEXT NOT NULL,
    changelog    VARCHAR(500),
    is_current   INTEGER NOT NULL DEFAULT 0 CHECK (is_current IN (0, 1)),
    published_by VARCHAR(100),
    published_at DATETIME,
    created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (prompt_id) REFERENCES prompts (id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_prompt_versions_prompt_id ON prompt_versions (prompt_id);

-- -----------------------------------------------------------------------------
-- 4. 知识库 / 文档 / 分段
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS knowledge_bases (
    id                   INTEGER PRIMARY KEY AUTOINCREMENT,
    name                 VARCHAR(200) NOT NULL,
    description          VARCHAR(500),
    status               VARCHAR(50) NOT NULL,          -- ready/indexing/error/empty
    document_count       INTEGER NOT NULL,
    segment_count        INTEGER NOT NULL,
    embedding_model      VARCHAR(100) NOT NULL,
    chunk_method         VARCHAR(20) NOT NULL,
    chunk_size           INTEGER NOT NULL,
    chunk_overlap        INTEGER NOT NULL,
    retrieval_strategy   VARCHAR(20) NOT NULL,
    top_k                INTEGER NOT NULL,
    similarity_threshold FLOAT NOT NULL,
    created_by           VARCHAR(100),
    created_at           DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS documents (
    id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    knowledge_base_id  BIGINT NOT NULL,
    file_name          VARCHAR(500) NOT NULL,
    file_type          VARCHAR(50) NOT NULL,
    file_size          VARCHAR(50),
    minio_path         VARCHAR(1000),
    status             VARCHAR(50) NOT NULL,           -- pending/processing/completed/failed
    segment_count      INTEGER NOT NULL,
    word_count         INTEGER NOT NULL,
    error_message      TEXT,
    uploaded_by        VARCHAR(100),
    processed_at       DATETIME,
    created_at         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (knowledge_base_id) REFERENCES knowledge_bases (id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_documents_kb_id ON documents (knowledge_base_id);

CREATE TABLE IF NOT EXISTS segments (
    id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    knowledge_base_id  BIGINT NOT NULL,
    document_id        BIGINT NOT NULL,
    position           INTEGER NOT NULL,
    content            TEXT NOT NULL,
    word_count         INTEGER NOT NULL,
    token_count        INTEGER NOT NULL,
    hit_count          INTEGER NOT NULL,
    created_at         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (knowledge_base_id) REFERENCES knowledge_bases (id) ON DELETE CASCADE,
    FOREIGN KEY (document_id) REFERENCES documents (id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_segments_kb_id ON segments (knowledge_base_id);
CREATE INDEX IF NOT EXISTS idx_segments_document_id ON segments (document_id);
CREATE INDEX IF NOT EXISTS idx_segments_kb_doc ON segments (knowledge_base_id, document_id);

-- -----------------------------------------------------------------------------
-- 5. 工具
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tools (
    id                  INTEGER PRIMARY KEY AUTOINCREMENT,
    name                VARCHAR(200) NOT NULL,
    description         TEXT,
    type                VARCHAR(50) NOT NULL,
    status              VARCHAR(50) NOT NULL,
    config              TEXT,                          -- JSON（MySQL: JSON）
    function_definition TEXT,                          -- JSON（MySQL: JSON）
    call_count_7d       INTEGER NOT NULL,
    success_rate        NUMERIC(5, 2) NOT NULL,
    avg_latency         INTEGER NOT NULL,
    created_by          VARCHAR(100),
    created_at          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_tools_name ON tools (name);

-- -----------------------------------------------------------------------------
-- 6. RBAC：用户 / 角色 / 权限 / 关联
--    角色挂租户维度；本期无 tenant_id 列，name 采用全局唯一索引落地「租户内唯一」。
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
    id               INTEGER PRIMARY KEY AUTOINCREMENT,
    username         VARCHAR(50) NOT NULL,
    email            VARCHAR(100) NOT NULL,
    hashed_password  VARCHAR(255) NOT NULL,
    is_active        INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    is_superuser     INTEGER NOT NULL DEFAULT 0 CHECK (is_superuser IN (0, 1)),
    last_login       DATETIME,
    created_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_users_username ON users (username);
CREATE UNIQUE INDEX IF NOT EXISTS uq_users_email ON users (email);

CREATE TABLE IF NOT EXISTS roles (
    id                  INTEGER PRIMARY KEY AUTOINCREMENT,
    code                VARCHAR(100) NOT NULL,         -- tenant_admin / regular_user / 自定义
    name                VARCHAR(100) NOT NULL,         -- 租户内唯一（本期全局唯一索引）
    description         VARCHAR(200),
    resource_scope      INTEGER NOT NULL DEFAULT 2 CHECK (resource_scope IN (1, 2, 3)),
                                                       -- 1=全局 2=当前租户 3=指定资源 ID 列表
    scope_resource_ids  TEXT,                          -- 范围=3 时的 JSON 数组字符串
    builtin             INTEGER NOT NULL DEFAULT 0 CHECK (builtin IN (0, 1)),
                                                       -- 内置角色可复制、不可删除（service 层校验）
    created_at          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_roles_code ON roles (code);
CREATE UNIQUE INDEX IF NOT EXISTS uq_roles_name ON roles (name);

CREATE TABLE IF NOT EXISTS permissions (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    code         VARCHAR(100) NOT NULL,                -- agent.read / system.role 等 28 条
    name         VARCHAR(100) NOT NULL,
    description  VARCHAR(200),
    created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_permissions_code ON permissions (code);

CREATE TABLE IF NOT EXISTS user_roles (
    user_id  BIGINT NOT NULL,
    role_id  BIGINT NOT NULL,
    PRIMARY KEY (user_id, role_id),
    FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    FOREIGN KEY (role_id) REFERENCES roles (id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_user_roles_role_id ON user_roles (role_id);

CREATE TABLE IF NOT EXISTS role_permissions (
    role_id       BIGINT NOT NULL,
    permission_id BIGINT NOT NULL,
    PRIMARY KEY (role_id, permission_id),
    FOREIGN KEY (role_id) REFERENCES roles (id) ON DELETE CASCADE,
    FOREIGN KEY (permission_id) REFERENCES permissions (id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_role_permissions_permission_id ON role_permissions (permission_id);

-- =============================================================================
-- 现有库升级：本脚本对已存在的 roles 表不会补列（IF NOT EXISTS 会跳过）。
-- 执行 init_data.sql 前，必须先按《数据库设计说明书》6.1 的幂等升级片段补三列：
--   resource_scope INTEGER NOT NULL DEFAULT 2 / scope_resource_ids TEXT /
--   builtin INTEGER NOT NULL DEFAULT 0
-- 该片段只做 ALTER TABLE ADD COLUMN，不删表、可重复运行；现有库的外键/索引
-- 不受本脚本 IF NOT EXISTS 影响，以 Alembic 迁移或按本脚本重建开发库为准。
-- 上线 MySQL 需另写 Alembic revision，类型映射见说明书第七节。
-- =============================================================================

-- =============================================================================
-- V1 目标态（本期不建表，代码尚未实现；仅作未来建表基线，保留注释不执行）
-- CREATE TABLE conversations (
--   id INTEGER PRIMARY KEY AUTOINCREMENT, agent_id BIGINT NOT NULL,
--   turn_count INTEGER NOT NULL, total_tokens INTEGER NOT NULL,
--   total_cost NUMERIC(10,6) NOT NULL, satisfaction INTEGER,
--   created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
--   updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
--   FOREIGN KEY (agent_id) REFERENCES agents (id) ON DELETE CASCADE
-- );
-- CREATE TABLE conversation_turns (
--   id INTEGER PRIMARY KEY AUTOINCREMENT, conversation_id BIGINT NOT NULL,
--   role VARCHAR(20) NOT NULL, content TEXT NOT NULL, trace TEXT,
--   created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
--   updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
--   FOREIGN KEY (conversation_id) REFERENCES conversations (id) ON DELETE CASCADE
-- );
-- =============================================================================
