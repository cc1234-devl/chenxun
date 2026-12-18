-- =============================================================================
-- 辰光 Agent 平台 — 初始化数据脚本（SQLite）
-- 配套：script.sql；执行顺序：先 script.sql，后 init_data.sql
-- 幂等：全部按业务键判存（permissions.code / roles.code / users.username），
--       可重复执行；不会覆盖已有行的名称或权限配置。
-- 内容：28 条权限目录 + 2 条内置角色 + 角色权限关联 + 演示账号 admin。
-- 注意：演示账号仅用于本地开发；上线前必须删除或修改密码。
-- =============================================================================

PRAGMA foreign_keys = ON;

-- -----------------------------------------------------------------------------
-- 1. 权限目录：5 类资源 × 5 操作 = 25 条 + 系统操作 3 条 = 28 条
--    业务码与 PROJECT_SPEC_V3.md 3.4 逐字一致。
-- -----------------------------------------------------------------------------
INSERT INTO permissions (code, name, description, created_at, updated_at)
SELECT v.code, v.name, v.description, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
FROM (
    SELECT 'agent.read'    AS code, '查看Agent'    AS name, 'Agent 列表与详情查询' AS description
    UNION ALL SELECT 'agent.create',   '创建Agent',   '创建 Agent 实例'
    UNION ALL SELECT 'agent.update',   '编辑Agent',   '修改 Agent 配置与状态'
    UNION ALL SELECT 'agent.delete',   '删除Agent',   '删除 Agent 实例'
    UNION ALL SELECT 'agent.invoke',   '调用Agent',   '对话、测试与调用 Agent'
    UNION ALL SELECT 'model.read',     '查看模型',    '模型与供应商列表查询'
    UNION ALL SELECT 'model.create',   '创建模型',    '创建模型与供应商'
    UNION ALL SELECT 'model.update',   '编辑模型',    '修改模型与供应商配置'
    UNION ALL SELECT 'model.delete',   '删除模型',    '删除模型与供应商'
    UNION ALL SELECT 'model.invoke',   '调用模型',    '模型连接测试与推理调用'
    UNION ALL SELECT 'prompt.read',    '查看Prompt',  'Prompt 列表与详情查询'
    UNION ALL SELECT 'prompt.create',  '创建Prompt',  '创建 Prompt'
    UNION ALL SELECT 'prompt.update',  '编辑Prompt',  '修改 Prompt 内容与版本'
    UNION ALL SELECT 'prompt.delete',  '删除Prompt',  '删除 Prompt 实例'
    UNION ALL SELECT 'prompt.invoke',  '调用Prompt',  'Prompt 测试与变量预览'
    UNION ALL SELECT 'kb.read',        '查看知识库',  '知识库、文档与分段查询'
    UNION ALL SELECT 'kb.create',      '创建知识库',  '创建知识库与上传文档'
    UNION ALL SELECT 'kb.update',      '编辑知识库',  '修改配置、重新索引与分段管理'
    UNION ALL SELECT 'kb.delete',      '删除知识库',  '删除知识库、文档与分段'
    UNION ALL SELECT 'kb.invoke',      '调用知识库',  '知识库检索与检索测试'
    UNION ALL SELECT 'tool.read',      '查看工具',    '工具列表与详情查询'
    UNION ALL SELECT 'tool.create',    '创建工具',    '注册新工具'
    UNION ALL SELECT 'tool.update',    '编辑工具',    '修改工具定义与启停状态'
    UNION ALL SELECT 'tool.delete',    '删除工具',    '删除工具实例'
    UNION ALL SELECT 'tool.invoke',    '调用工具',    '工具测试与调用'
    UNION ALL SELECT 'system.user',    '用户管理',    '用户 CRUD、密码与状态管理'
    UNION ALL SELECT 'system.role',    '角色管理',    '角色 CRUD、权限配置与用户角色分配'
    UNION ALL SELECT 'system.resource','资源管理',   '资源类型配置与资源授权'
) v
WHERE NOT EXISTS (SELECT 1 FROM permissions p WHERE p.code = v.code);

-- -----------------------------------------------------------------------------
-- 2. 内置角色（租户级，builtin=1：可复制、不可删除）
--    resource_scope=2 表示「当前用户所在租户」。
-- -----------------------------------------------------------------------------
INSERT INTO roles (code, name, description, resource_scope, scope_resource_ids, builtin, created_at, updated_at)
SELECT 'tenant_admin', '租户管理员', '本租户全部资源操作 + 用户/角色/资源管理', 2, NULL, 1, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
WHERE NOT EXISTS (SELECT 1 FROM roles WHERE code = 'tenant_admin');

INSERT INTO roles (code, name, description, resource_scope, scope_resource_ids, builtin, created_at, updated_at)
SELECT 'regular_user', '普通用户', '本租户 5 类资源的读写删调用，不含系统操作', 2, NULL, 1, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
WHERE NOT EXISTS (SELECT 1 FROM roles WHERE code = 'regular_user');

-- -----------------------------------------------------------------------------
-- 3. 角色权限：tenant_admin = 28 条；regular_user = 25 条（不含 system.*）
-- -----------------------------------------------------------------------------
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.code IN (
    'agent.read','agent.create','agent.update','agent.delete','agent.invoke',
    'model.read','model.create','model.update','model.delete','model.invoke',
    'prompt.read','prompt.create','prompt.update','prompt.delete','prompt.invoke',
    'kb.read','kb.create','kb.update','kb.delete','kb.invoke',
    'tool.read','tool.create','tool.update','tool.delete','tool.invoke',
    'system.user','system.role','system.resource'
)
WHERE r.code = 'tenant_admin'
  AND NOT EXISTS (
      SELECT 1 FROM role_permissions rp
      WHERE rp.role_id = r.id AND rp.permission_id = p.id
  );

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.code IN (
    'agent.read','agent.create','agent.update','agent.delete','agent.invoke',
    'model.read','model.create','model.update','model.delete','model.invoke',
    'prompt.read','prompt.create','prompt.update','prompt.delete','prompt.invoke',
    'kb.read','kb.create','kb.update','kb.delete','kb.invoke',
    'tool.read','tool.create','tool.update','tool.delete','tool.invoke'
)
WHERE r.code = 'regular_user'
  AND NOT EXISTS (
      SELECT 1 FROM role_permissions rp
      WHERE rp.role_id = r.id AND rp.permission_id = p.id
  );

-- -----------------------------------------------------------------------------
-- 4. 演示账号（bcrypt hash of "123456"，与 init_data.py 一致）
--    is_superuser=0：平台无跨租户超管角色，权限完全来自 tenant_admin 角色。
-- -----------------------------------------------------------------------------
INSERT INTO users (username, email, hashed_password, is_active, is_superuser, created_at, updated_at)
SELECT 'admin', 'admin@example.com',
       '$2b$12$eaAPXitRbzS3UZVO8WSpau4v1MNf.G2sQCAiVH82ZXe6.10mGH7Tm',
       1, 0, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
WHERE NOT EXISTS (SELECT 1 FROM users WHERE username = 'admin');

INSERT INTO user_roles (user_id, role_id)
SELECT u.id, r.id
FROM users u JOIN roles r ON r.code = 'tenant_admin'
WHERE u.username = 'admin'
  AND NOT EXISTS (
      SELECT 1 FROM user_roles ur WHERE ur.user_id = u.id AND ur.role_id = r.id
  );

-- =============================================================================
-- Redis 初始化（SQL 无法执行，下列为等价 redis-cli 命令，人工按需执行）
-- 验证码：登录前置校验，5 分钟过期；本地开发使用 fakeredis，无需真实服务。
--   redis-cli SET captcha:<uuid> <4位验证码> EX 300
--   redis-cli TTL captcha:<uuid>
-- JWT：V3 裁决 D1 以代码现状为基线 —— 30 分钟固定过期、载荷含 roles，
--      本期不写入 Redis、不实现刷新/登出；token 失效联动属演进方向。
-- =============================================================================

-- =============================================================================
-- 可选：存量旧数据清洗（源自 init_data.py 的冒号权限码与 admin/operator 角色）
-- 执行前必须备份 chenguang.db，并先导出「用户-旧角色」对照清单人工核对；
-- 默认不自动把旧 admin 成员升级为 tenant_admin（避免越权）。
-- 下列语句默认注释，确认后再解除注释执行：
-- DELETE FROM role_permissions WHERE permission_id IN (
--     SELECT id FROM permissions WHERE code LIKE '%:%'
-- );
-- DELETE FROM user_roles WHERE role_id IN (
--     SELECT id FROM roles WHERE code IN ('admin', 'operator')
-- );
-- DELETE FROM permissions WHERE code LIKE '%:%';
-- DELETE FROM roles WHERE code IN ('admin', 'operator');
-- 之后重新执行本脚本，为存量用户挂 regular_user（按 PRD V3 3.5 默认规则）。
-- 若沿用现状 admin 账号：其 is_superuser=1 且持旧 admin 角色，本脚本按用户名
-- 判存不会覆盖，须人工执行 UPDATE users SET is_superuser = 0 WHERE username = 'admin';
-- 并按核对结果重挂角色；上线前必须删除演示账号或修改密码。
-- =============================================================================
