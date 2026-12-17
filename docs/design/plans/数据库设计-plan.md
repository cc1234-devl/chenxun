# 数据库设计 计划书

> **For agentic workers:** 本计划书为**纯文档计划书**——不编写实现代码/迁移脚本，全部产出为数据模型设计文档（内嵌 Mermaid 类图与 ER 图）。任务以检查单跟踪，验收为人工核对。

**Goal:** 为辰光 Agent 平台 V2 产出完整数据模型设计：概念模型（类图）+ 物理模型（ER 模型），覆盖 V1 既有 12+ 表与 V2 RBAC 新增/变更（roles 扩列、permissions 目录、user_roles、role_permissions、users.role 废弃条款的现状核查——经核实该列实际缺失，按条件分支处理）。

**Architecture:** 物理模型以 Alembic 迁移脚本（`alembic/versions/*.py`）为现状基线，以 PRD 3.1~3.4 为 V2 目标态；概念模型用 Mermaid classDiagram 表达实体-属性-关系，物理模型用 Mermaid erDiagram 表达表-列-类型-索引-外键。V2 数据变更（新列、权限目录数据迁移、存量用户角色迁移）全部标注为「由 Alembic 迁移实现」，本计划书只定义目标结构，不写迁移脚本。

**Tech Stack:** MySQL 8（utf8mb4）；SQLAlchemy 异步 ORM（BaseModel: id BigInteger 自增 + created_at/updated_at 自动维护）；Alembic 迁移；JSON 列（mysql JSON）。

**Spec:** `docs/prd/PROJECT_SPEC_V2.md`（3.1~3.5 数据模型章节为权威）；`docs/PROJECT_SPEC.md`（5.1 ORM 模型速查、6.1）；现状基线 `alembic/versions/*.py`（12 个迁移，已核实）；`docs/design/plans/系统架构-plan.md`（权限码族命名）。

## Global Constraints

- 主键统一 `id BIGINT AUTO_INCREMENT`；所有表含 `created_at` / `updated_at`（DATETIME，DB 默认 now()）——BaseModel 约定。
- 字段命名 snake_case；注释列（comment）必填，文案用中文。
- 关联表（user_roles / role_permissions）复合主键，外键 ondelete CASCADE（与现有迁移一致）。
- `users.role` 字段（PRD 3.1 声称「废弃保留、不再读写」）：**经核实当前 12 个迁移与 chenguang.db 中该列实际不存在**——差异表须显式列示此偏差；迁移规则中「存量值→角色实例映射」保留为条件分支（若列存在则映射），当前库为空操作。
- `users.resource_scope` / `resource_scope_ids`：V2 起不再作为授权依据，仅保留作迁移来源（PRD 3.1）。
- 角色挂租户维度：`name` 租户内唯一（PRD 3.2）。
- 权限目录固定 28 条：5 资源类 × 5 操作（agent/model/prompt/kb/tool × read/create/update/delete/invoke）+ 3 系统类（system.user / system.role / system.resource）（PRD 3.3，code 逐字一致）。
- 内置角色 2 条：tenant_admin（当前租户，25 资源权限 + 3 系统权限）、regular_user（当前租户，25 资源权限，无 system.*），`builtin=true`（PRD 3.2）。
- 关联表结构不变：user_roles(user_id, role_id)、role_permissions(role_id, permission_id) 复合主键（PRD 3.3/3.4）。
- 智能助手无数据模型（PRD 4.9 / A-V2-08）——本设计不出现助手相关表。
- 不设跨租户超管角色表（PRD 第五节）。
- 交付物：`docs/design/数据库设计-V2.md`（本文档成稿后），全部 Mermaid 图 GitHub 可渲染，**不产出 .sql / .py 迁移脚本**。
- **本期交付边界（已定稿）**：本期仅交付三份计划书；上述成稿文档/原型由后续会话按计划执行，届时重新走审核流程。

## Review Focus

- **现状基线与 PRD 的字段差距**：PRD 3.1 声称 users 已有 phone/avatar/department/position/status/resource_scope/resource_scope_ids 等「不变」字段，但现存 12 个迁移中 users 表仅有 username/email/hashed_password/is_active/is_superuser/last_login——计划书必须显式列出「目标态 vs 现状」差异表，并给出取舍（补列 or 视为 PRD 描述性偏差）。评审时逐行核对该差异表。
- **缺失的 V1 表**：PRD V1 数据模型清单含 conversations / conversation_turns，但现存迁移中无这两表（对话日志、数据分析模块的读依赖）——ER 图是否包含、按什么字段定义，需在计划书中给出目标字段清单并标注「V1 目标态，代码未建表」。
- 内置角色「可复制不可删除」的约束在物理层如何表达（无 DB 级约束，靠 service 层校验 + `builtin` 列）——ER 图注释与验收 A-V2-06 需对应说明。
- `roles.name` 租户内唯一：当前库无租户表、无 tenant_id 列——唯一性约束落地层**已拍板：本期建全局唯一索引**（不引入 tenant_id，「租户内唯一」语义标注为多租户化后收紧），见 Task 4 Step 2 决策①。
- 存量数据迁移（存量用户→regular_user；users.role 非空值→角色实例——**该列现状缺失，规则为条件分支，当前库空操作**，见 Task 3 Step 2）的幂等性与回滚：降级（downgrade）是否回滚数据映射，计划书中给出原则。

---

## 交付物

- `docs/design/数据库设计-V2.md`（成稿，含概念类图 + 物理 ER 图 + V2 变更明细 + 现状差异表 + 数据迁移规则）

---

### Task 1: 概念模型（类图）

**Files:**
- Create: `docs/design/数据库设计-V2.md` → 章节 `## 一、概念模型`

**Interfaces:**
- Produces: 实体清单与关系命名（User/Role/Permission/Agent/Model/ModelProvider/Prompt/KnowledgeBase/Document/Segment/Conversation/ConversationTurn + 4 条关系），供 Task 2 物理建模逐一对应。

- [ ] **Step 1: 画 RBAC 核心类图**

Mermaid `classDiagram`：User ──M:N── Role（user_roles）──M:N── Permission（role_permissions）；Role 属性含 resource_scope/scope_resource_ids/builtin；Permission 属性含 code/name/description。标注「用户有效权限 = 全部角色权限并集」的语义箭头（虚线，非物理关系）。

- [ ] **Step 2: 画业务域类图**

同文件第二个 `classDiagram`：Agent(1)──(N)AgentVersion；Agent ──(N)1── Model ──(N)1──ModelProvider；Agent ── 引用 Prompt / KnowledgeBase / **Tool**（config 内引用，虚线表示弱引用；Tool 实体：name/description/type/config/function_definition/统计列，按现有 tools 表定义）；KnowledgeBase(1)──(N)Document(1)──(N)Segment；Agent(1)──(N)Conversation(1)──(N)ConversationTurn。关系基数按现有迁移核实（已核实：`agents.model_id` 为可空列且**有 DB 外键** `FOREIGN KEY → models.id ON DELETE SET NULL`，即弱引用语义——实线标注外键、注明 SET NULL，勿画成虚线；对照脚本 `cd4754f0e4da`）。

- [ ] **Step 3: 实体-属性对照表**

每个实体一节小表：属性名 | 概念类型 | 说明 | V2 标记（新增/变更/不变）。users 与 roles 的 V2 变更行逐字引 PRD 3.1/3.2 说明。

- [ ] **Step 4: 验收检查单**

- [ ] 两张类图覆盖 V1 全部 12 实体 + RBAC 2 实体（Role/Permission）+ 2 条 M:N 关系（user_roles/role_permissions）（与 PRD 一致，无新增）
- [ ] 类图中无智能助手实体

---

### Task 2: 物理模型（ER 图 + 表定义）

**Files:**
- 章节: `## 二、物理模型`

**Interfaces:**
- Consumes: Task 1 实体与关系清单。
- Produces: 全量表结构定义（字段/类型/索引/外键），供迁移实现阶段直接照抄。

- [ ] **Step 1: 画全局 ER 图**

Mermaid `erDiagram`：所有表 + 关系线（实线 1-N 外键、虚线 弱引用/无 DB 约束），关联表作为中间实体画出。

- [ ] **Step 2: V2 变更表 DDL 级定义**

逐表列出目标字段清单（列名/类型/可空/默认/索引/注释）：

- **users**（变更）：现状列 + PRD 3.1「不变」列差距 → 先产出「现状差异表」（详见 Task 4 Step 1），再定目标列集；PRD 声称的 `role` 列经核实现状缺失，目标列集不含该列（仅差异表标注「列现状缺失，本期不补列」），**不得在目标 DDL 中补写 role 列**。
- **roles**（变更，现表缺 3 列）：新增 `resource_scope INT NOT NULL DEFAULT 2`（1全局/2当前租户/3指定列表）、`scope_resource_ids TEXT NULL`（存 JSON 数组字符串，范围=3 时填充，列类型按 PRD 3.2 为 text、非 mysql JSON 列；JSON 类型仅用于既有 tags/config/variables 等列）、`builtin BOOLEAN NOT NULL DEFAULT false`；`name` 建全局唯一索引（租户内唯一的落地层已定稿，见 Task 4 Step 2 决策①）。
- **permissions**（数据变更）：表结构不变；目标数据 = 28 条权限目录，逐条列出 code/name/description 值。
- **user_roles / role_permissions**：结构维持（复合主键、CASCADE），无变更。

- [ ] **Step 3: V1 既有表目标态定义**

对 agents/agent_versions/models/model_providers/prompts/prompt_versions/knowledge_bases/documents/segments/tools 按现有迁移逐表抄录字段（以 `alembic/versions` 为准），标注与 PRD 一致性；对 **conversations / conversation_turns** 按 PRD V1 数据模型清单 + 前端类型（`app/src/services/` 中 conversation 类型）给出目标字段清单，标注「代码未建表，V1 目标态」。

- [ ] **Step 4: 索引设计**

列出全部索引：唯一（roles.name、roles.code、permissions.code、users.username/email）、高频查询（user_roles.role_id、role_permissions.role_id、agents.model_id、documents.knowledge_base_id、segments.knowledge_base_id+document_id、审计类查询预留）。

- [ ] **Step 5: 验收检查单**

- [ ] ER 图与 Task 1 类图实体一一对应，无孤儿实体
- [ ] 28 条权限 code 与 PRD 3.3 逐字一致
- [ ] 所有新增列标注「由 Alembic 迁移实现」，文中无 CREATE TABLE 语句

---

### Task 3: 数据迁移规则章节（文档描述，不写脚本）

**Files:**
- 章节: `## 三、V2 数据迁移规则`

**Interfaces:**
- Consumes: Task 2 的 roles 新列与 permissions 目录。

- [ ] **Step 1: 内置角色初始化规则**

描述迁移内容，**执行顺序固定为 ① 清洗旧数据 → ② 初始化内置角色与 28 条权限 → ③ 存量用户挂角色（按 Step 2 规则）**：② 插入 2 条 roles（tenant_admin/regular_user，builtin=true，resource_scope=2）+ 角色权限关联（tenant_admin 28 条、regular_user 25 条无 system.*），幂等写法原则（按 code 判存）。① **存量旧数据清洗（决策④）**：删除 chenguang.db 中约 12 条冒号分隔旧权限码（`user:list`/`role:assign` 等）及其 role_permissions 关联、旧角色 admin/operator 及既有 user_roles 关联；清洗前输出「用户-旧角色」对照清单供人工核对，清洗操作幂等（按 code 判存再删）。**角色映射限定（对齐 PRD 3.4）**：PRD 3.4 仅授权「存量用户全量挂 regular_user」+「users.role 非空可匹配则映射」两条，后者在本库为空操作——故**默认全量挂 regular_user（不扩权、不收权）**；旧 admin 成员升级 tenant_admin 属本库特例（权限扩大，PRD 无授权依据），**不内置自动升级逻辑**，以对照清单人工勾选为准，映射表随成稿给出。Step 1 的映射表述仅指「映射关系来源」，实际写入一律以 Step 2 规则 + 人工勾选结果为准。

- [ ] **Step 2: 存量用户角色映射规则**

按 PRD 3.4：① 全部存量用户自动挂 regular_user（与 V1 行为一致，不收权）；② **条件式规则**：若存量库 `users.role` 列非空且能匹配 roles.code，则改挂对应角色；经核实当前 12 个 Alembic 迁移中 **users 表实际不存在 role 列**（chenguang.db 实测亦无），故规则②在当前库为**空操作**，成稿文档中须显式标注「role 列为 PRD 3.1 声称的 V1 废弃列，现状缺失，映射规则保留为条件分支」；③ 匹配不上的默认 regular_user。规则表：源条件 → 目标 user_roles 行（每行标注「当前库命中情况」）。

- [ ] **Step 3: 回滚原则**

downgrade 仅回滚结构变更（删列），数据映射不自动逆操作（用户已分配角色属业务数据）；写明「downgrade 后需人工清理 user_roles」的处置。

- [ ] **Step 4: 验收检查单**

- [ ] 规则可逐条翻译为迁移脚本（评审用，非本计划交付物）
- [ ] 与验收 A-V2-01（存量用户=普通用户行为）/A-V2-02（无 system 权限）对应

---

### Task 4: 现状差异表 + 已定稿决策项 + 成稿

**Files:**
- 章节: `## 四、现状差异与待拍板项` + 文档成稿

**Interfaces:**
- Consumes: Task 1~3 全部结论。

- [ ] **Step 1: 现状差异表**

逐行列出「PRD 声称 / 现存迁移 / 目标态 / 处置」四列：users 缺失的 `role`（PRD 3.1 声称的 V1 废弃列，实际不存在）、phone/avatar/department/position/status/resource_scope(_ids) 列、conversations/conversation_turns 未建表、roles 缺 3 列、permissions 数据未初始化 28 条，以及「chenguang.db 存量旧数据」（约 12 条冒号分隔旧权限码 `user:list`/`role:assign` 等 + 旧角色 admin/operator 及既有 user_roles 关联，源自 init_data.py）与 28 条新目录并存的问题——**处置已定稿（决策④）：清洗旧权限 code 与旧角色数据，并按语义映射至新 28 条目录，映射表随成稿文档给出**。处置列按已拍板结论填写：users 缺失字段（含 role）本期不补列（仅差异表标注）；conversations 两表本期不建（标「V1 目标态」）；roles 3 列与 permissions 目录为本期 RBAC 迁移内容（见 Task 3）。

- [ ] **Step 2: 已定稿决策项**（本期已拍板，成稿时按此执行，不再列为待拍板）：① roles.name 租户内唯一：本期采用全局唯一索引（现状无租户表/tenant_id），「租户内唯一」语义标注为多租户化后收紧，不引入 tenant_id；② users 缺失的 V1 字段（phone/avatar/department/position/status/resource_scope(_ids)）本期不补列，视为 PRD 描述性偏差，仅差异表标注；③ conversations/conversation_turns 本期不建表，ER 图标「V1 目标态，代码未建表」，对话日志/数据分析数据源标注「未就绪」；④ chenguang.db 存量旧权限码（约 12 条冒号分隔）与旧角色 admin/operator：**清洗**并按语义映射至 28 条新目录，映射表随成稿给出（Task 3 迁移内容之一）；**角色映射限定：默认全量挂 regular_user，旧 admin 成员升级 tenant_admin 为本库特例，以清洗前对照清单人工勾选为准、迁移不内置自动升级**（Task 3 Step 1）。

- [ ] **Step 3: 成稿与自查**

文档头（版本/日期/关联路径）；自查：① Global Constraints 逐条落点；② Review Focus 5 项各有一处承载；③ 与系统架构计划术语一致（权限码族、错误码 14003 场景与授权判定章节引用 3.5 模型）；④ Mermaid 语法通过渲染校验。

- [ ] **Step 4: 提交说明**

文档提交统一由外层 `rongchuang-review-commit-push` 流程负责（commit 消息由用户指定），本计划书不预设提交步骤与提交信息。
