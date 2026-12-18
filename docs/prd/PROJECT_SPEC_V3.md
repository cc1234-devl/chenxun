# 辰光Agent平台 — 需求说明书 V3（全量版）

> 本文档为**全量需求基线**，整合以下两份文档：
>
> - **V1**：《PROJECT_SPEC.md》项目说明书（7 业务模块 + 系统管理，已验收）
> - **V2**：《PROJECT_SPEC_V2.md》增量需求说明书（RBAC 模块 + 智能助手预留）
>
> V3 生效后，V1、V2 两份文档不再作为需求依据；后续版本（V4+）继续采用增量文档方式，未提及的需求维持本文档现状。

## 版本记录

| 版本 | 日期 | 变更说明 |
|------|------|---------|
| V1 | 2026-11-02 | 初版需求（7 业务模块 + 系统管理），已验收 ¹ |
| V2 | 2026-12-17 | 新增 RBAC 模块（认证 + 授权）；新增智能助手模块（预留，本期不实现）；用户表 `role` 字段废弃，改为 RBAC 角色体系；错误码新增 14003 |
| V3 | 2026-12-18 | 整合 V1 + V2 形成全量需求基线；两版冲突处以 V2 为准。V1 的工程性细节（完整目录结构树、前端类型定义速查、完整路由表等）未并入本文档，以 V1 原文及 `app/docs/` 为准（见第十四节） |

> ¹ **口径说明**：各版原文中的"8 业务模块"按功能域列举实为 **7 个业务模块（Agent、模型、Prompt、知识库、工具、对话日志、数据分析）+ 系统管理**，本文档起统一为"7 业务模块 + 系统管理"。V1 源文档变更记录中的 2026-03 日期为历史快照原样保留，与 V2 所记 V1 定稿日期（2026-11-02）并存，未做修订。

---

## 一、项目概述

辰光Agent平台是一个**企业级AI Agent管理平台**，提供 Agent 全生命周期管理、知识库(RAG)管理、Prompt 工程、模型管理、工具编排、对话日志分析、RBAC 访问控制，并预留面向平台使用者的智能助手能力。

平台由以下功能域组成：

| 功能域 | 状态 | 说明 |
|--------|------|------|
| Agent 管理 / 模型管理 / Prompt 管理 / 知识库管理 / 工具管理 / 对话日志 / 数据分析 | 一期已验收 | 7 个业务模块，维持原样 |
| 系统管理（用户/审计/接口密钥/告警/设置/资源管理） | 一期已验收 | 其中用户管理、角色管理、资源管理接入 RBAC 授权 |
| RBAC（认证 + 授权） | V2 新增 | 认证维持一期机制（JWT 载荷增加角色）；授权为新增三级模型 |
| 智能助手 | V2 预留 | 仅需求占位，本期不实现、不建 API |

### 技术架构

项目采用**前后端分离**架构：

- **后端**：Python 3.13 + FastAPI（异步），位于根目录 `src/`
- **前端**：React 19 + TypeScript + Vite，位于 `app/` 目录
- **数据库**：MySQL（SQLAlchemy 异步 ORM），迁移使用 Alembic。**本地开发免 Docker**：默认 SQLite（`sqlite+aiosqlite`）+ fakeredis（内存缓存，接口与 Redis 一致）；MySQL/Redis/MinIO 真实服务经 `docker compose -f docker/docker-compose.yaml up -d` 可选启用
- **缓存**：Redis（验证码存储、JWT 存储）
- **部署**：Docker Compose

RBAC 不引入新组件：新增数据表（roles、permissions、user_roles、role_permissions）通过 Alembic 迁移创建，内置角色初始化与存量用户迁移在同一迁移中完成（数据迁移脚本）。

### 开发状态（截至 V1）

| 层 | 状态 |
|---|---|
| 后端 — RBAC 模块（用户/角色/权限/认证/验证码） | ✅ 已实现 |
| 后端 — Agent/模型/Prompt/知识库/工具等业务模块 | ❌ 待实现 |
| 前端 — 全部页面 UI + Mock 数据 | ✅ 已实现 |
| 前端 — 对接真实后端 API | ❌ 待实现（已预留 API 层） |

---

## 二、范围界定

### 2.1 本期范围

- 一期已验收的 **7 个业务模块**（Agent、模型、Prompt、知识库、工具、对话日志、数据分析）及系统管理，**维持不变**；各接口统一接入 RBAC 授权校验。
- **RBAC 模块**（V2 新增）：认证 + 授权，全部以后端 API + 数据模型落地。
- **智能助手模块**（V2 预留）：仅定义需求占位。

### 2.2 明确非目标（本期不做）

- ❌ 智能助手的功能实现（仅需求占位，不建 API、不建数据模型、不接入界面）
- ❌ 平台级超管/跨租户角色（角色全部挂在租户维度）
- ❌ 认证安全基线升级（密码哈希方式、密码复杂度策略、失败锁定等沿用一期现状）
- ❌ RBAC 管理界面（前端另行开发）
- ❌ SSO / OAuth2 / LDAP 等外部身份源
- ❌ 数据模型、API、前端交互规范以外的实现细节

### 2.3 前端范围

- RBAC 功能本期**不存在新 UI**（与 V1 一致，前端另行开发）。
- 后续接入前端时，RBAC 相关页面（角色管理、用户分配角色）基于现有 UI 规范（v1-v10 HTML 原型体系）扩展，不在本期范围。
- 智能助手本期无前端。

---

## 三、数据模型

> 一期基线表维持原样；本节完整列出基线表 + V2 新增/变更，冲突处以 V2 为准。

### 3.1 基线表（一期，维持原样）

| 表 | 说明 | 关键字段 |
|----|------|---------|
| `agents` | Agent | name, description, type, status, model_id, config（JSON）等 |
| `agent_versions` | Agent 版本 | changelog, is_current |
| `models` | 模型 | name, model_id, provider_id, capabilities, context_length, 价格, is_default |
| `model_providers` | 模型供应商 | type(openai/anthropic/aliyun/azure/local/custom), endpoint, status |
| `prompts` | Prompt | name, category, tags, content, variables, version, status(draft/published) |
| `prompt_versions` | Prompt 版本 | content, changelog, is_current |
| `knowledge_bases` | 知识库 | name, status(ready/indexing/error/empty), embedding_model, 分段/检索策略配置 |
| `documents` | 知识库文档 | file_name, file_type, status(pending/processing/completed/failed), minio_path |
| `segments` | 分段 | content, token_count, keywords, hit_count |
| `conversations` | 对话 | agent_id, turn_count, total_tokens, total_cost, satisfaction |
| `conversation_turns` | 对话轮次 | role, content, trace（JSON 链路追踪） |
| `users` | 用户 | username, email, password, phone, avatar, department, position, status, is_active, is_superuser, last_login_at, resource_scope, resource_scope_ids（V1 后端已实现表另含 `role` 字段，V2 废弃，见 3.2） |

后端 ORM 已实现部分（截至 V1）：`users`、`roles`（V2 语义重建）、`permissions`、`user_roles`、`role_permissions` 五表及关联关系；其余表随业务模块实现创建。

### 3.2 用户（users）— V2 变更

| 变更项 | 说明 |
|--------|------|
| `role` 字段 | **废弃**。V1 中用户表含 `role`（text，扁平角色字段）。改为由 `user_roles` 关联表管理；该字段保留但不再读写，由迁移脚本完成存量值 → 角色实例的映射 |
| 其余字段 | 不变：username、email、password、phone、avatar、department、position、status、is_active、is_superuser、last_login_at、resource_scope、resource_scope_ids |

> 说明：`resource_scope` / `resource_scope_ids` 在 V1 为「粗粒度」范围概念。V2 中**资源范围以角色为准**（见 3.3），用户表这两个字段仅作为迁移来源，V2 之后不再作为授权判断依据。

### 3.3 角色（roles）— V2 新增

| 字段 | 类型 | 说明 |
|------|------|------|
| id | long | 主键 |
| name | varchar(100) | 角色名称（租户内唯一），如"租户管理员" |
| code | varchar(50) | 角色编码，如 `tenant_admin`、`regular_user` |
| description | varchar(500) | 描述 |
| resource_scope | int | 资源范围，三档：1=全局（可操作所有租户资源）、2=当前用户所在租户、3=指定资源 ID 列表 |
| scope_resource_ids | text | 范围=3 时，资源 ID 列表（JSON 数组） |
| builtin | bool | 是否内置角色（内置角色可复制、不可删除） |
| created_at / updated_at | timestamp | |

**角色挂在租户维度**：每个租户可自定义自己的角色并给本租户成员分配；平台不设跨租户的超管角色（明确非目标，见 2.2）。

**内置角色（随迁移初始化，租户级）**：

| 角色 | code | resource_scope | 权限 | builtin |
|------|------|----------------|------|---------|
| 租户管理员 | `tenant_admin` | 当前租户 | 本租户范围内 5 类资源全部操作 + 系统操作（用户管理、角色管理、资源管理） | 是 |
| 普通用户 | `regular_user` | 当前租户 | 本租户范围内 5 类资源的 读/创建/编辑/删除/调用，**不含**系统操作 | 是 |

### 3.4 权限（permissions）— V2 新增

权限 = 资源类型 × 操作 + 系统操作，以 `code` 唯一标识。

**资源类权限（5 类 × 5 操作 = 25 条）**

| 资源类型 | 读 | 创建 | 编辑 | 删除 | 调用 |
|---------|----|------|------|------|------|
| Agent | `agent.read` | `agent.create` | `agent.update` | `agent.delete` | `agent.invoke` |
| 模型 | `model.read` | `model.create` | `model.update` | `model.delete` | `model.invoke` |
| Prompt | `prompt.read` | `prompt.create` | `prompt.update` | `prompt.delete` | `prompt.invoke` |
| 知识库 | `kb.read` | `kb.create` | `kb.update` | `kb.delete` | `kb.invoke` |
| 工具 | `tool.read` | `tool.create` | `tool.update` | `tool.delete` | `tool.invoke` |

> 「调用」语义与各模块「调用/使用」接口一致（如 Agent 对话、模型测试、Prompt 测试、知识库检索/测试、工具测试/调用）。

**系统类权限（3 条，对应系统管理）**

| 操作 | code | 说明 |
|------|------|------|
| 用户管理 | `system.user` | 用户 CRUD、修改用户密码、改状态 |
| 角色管理 | `system.role` | 角色 CRUD、角色配置权限、给用户分配/取消角色 |
| 资源管理 | `system.resource` | 资源类型配置 CRUD、资源授权（用户-资源绑定） |

**角色 ↔ 权限**：多对多关联表 `role_permissions`。

### 3.5 用户 ↔ 角色 — V2 新增

- 关联表 `user_roles`。
- 迁移规则：**存量用户自动挂「普通用户」角色**，行为与 V1 一致（不做任何权限收紧）；原 `users.role` 字段值非空且能匹配到角色的，映射为对应角色。

### 3.6 授权判断模型（总览）

```
用户 ──(user_roles)──> 角色 ──(role_permissions)──> 权限(资源类型 × 操作)
                              │
                              └── resource_scope(全局 / 租户 / 指定资源 ID 列表)

用户有效权限 = 其所有角色权限的并集
授权判定：存在任一角色，同时满足
  ① 该角色拥有请求的权限 code
  ② 该角色 resource_scope 覆盖目标资源
→ 放行；否则 403
```

---

## 四、功能模块

### 4.1 Agent 管理

共 6 个功能：**配置管理、版本管理、测试、监控、数据看板、API 密钥管理**。

- 维持一期验收内容不变。
- **V2 变更**：所有接口接入授权校验（权限码 `agent.*`，判定模型见 3.6，接入规范见第五节）。

### 4.2 模型管理

共 12 个功能：**模型 CRUD/启停、Provider CRUD/启停、连接测试、测试集 CRUD/执行/结果、测试报告**。

- 维持一期验收内容不变。
- **V2 变更**：接入授权 `model.*`（Provider 归入 `model.*` 管理域）。

### 4.3 Prompt 管理

共 7 个功能（一期验收范围）。

- **V2 变更**：接入授权 `prompt.*`。

### 4.4 知识库管理

共 12 个功能（一期验收范围，覆盖知识库 CRUD、文档上传/处理、分段管理、检索测试、重新索引等）。

- **V2 变更**：接入授权 `kb.*`。

### 4.5 工具管理

共 11 个功能（一期验收范围，覆盖工具注册/CRUD、测试、启用/禁用、调用日志等）。

- **V2 变更**：接入授权 `tool.*`。

### 4.6 对话日志

维持一期验收内容（对话列表/详情、标注、导出、链路追踪）。

- **V2 变更**：对话日志的读取权限归入 `agent.read`（日志属于 Agent 资源的读操作）。
- API 调用审计维持 V1：记录用户 ID、时间戳、IP、请求摘要、响应摘要、耗时。

### 4.7 数据分析

共 5 个功能：**调用分析、成本分析、质量评估、趋势图、导出 CSV**。

- **V2 变更**：接入授权，读权限归入 `agent.read`。

### 4.8 RBAC 模块（V2 新增）⭐

**认证（一期已实现，V2 维持；V3 基线见 4.11.2 裁决）**：

| 功能 | 说明 |
|------|------|
| 用户登录 | 账号密码 + 验证码 + JWT（30 分钟固定有效期，`Authorization: Bearer` 传递，机制不变；V2 增量仅调整载荷）。**JWT 载荷新增 `roles` 字段**（角色 code 列表） |
| 用户修改密码 | 修改后既有 token 立即失效，重新登录生效 |
| 用户改状态 | 禁用后 token 立即失效 |
| **角色变更** | 用户角色被分配/取消后，**其既有 token 立即失效**，重新登录后生效（V2 新增） |

> 注：V2 原文中「8位 token + Redis 存 JWT + 60分钟滑动过期 + 刷新/登出」表述与一期代码现状不符，经 V3 裁决（D1，见 4.11.2）**不作为基线**，降级为演进方向；上表「token 立即失效」类条目本期以「重新登录生效」为验收下限。

**授权（V2 新增）**：

| 功能 | 说明 |
|------|------|
| 角色管理 | 角色 CRUD + 搜索（名称/描述模糊）+ 分页；内置角色可复制、不可删除 |
| 角色配置权限 | 为角色勾选权限（资源类型 × 操作 + 系统操作）、设置资源范围（三档 + 指定资源 ID 列表） |
| 用户角色分配 | 为用户分配/取消角色（多对多） |
| 用户有效权限查询 | 查询某用户经所有角色合并后的有效权限清单 |
| 授权判定 | 各资源模块与系统管理接口的请求，按 3.6 模型判定；不通过返回 403 + 错误码 14003 |

### 4.9 智能助手（预留，本期不实现）

- **定位**：面向**平台使用者**的助手。用户用自然语言完成平台操作，例如：
  - "帮我建一个客服 Agent，接这个模型" → 助手调用 Agent 创建能力
  - "我的知识库最近调用量怎么样" → 助手调用数据分析能力
  - "查一下这个 Agent 最近的失败对话" → 助手调用对话日志/监控能力

  本质是平台内置、以对话形式操作平台现有功能的一个 Agent。

- **后续实现时的核心能力清单**（本期仅定义，不开发）：
  1. 自然语言意图识别，映射到平台现有功能/接口
  2. 基于工具调用（function calling / tool use）执行平台操作
  3. **权限继承**：助手代替用户操作，全程受该用户 RBAC 权限约束——助手不能做用户本身没权限的事，助手产生的资源归属用户所在租户
  4. 对话上下文保持，多轮任务引导（如建 Agent 时缺参数则追问）
  5. 操作结果的结构化回显（如创建成功返回资源 ID 与链接）

- **本期不做**：不建 API、不建数据模型、不接入界面。本节为需求占位，实现另立版本需求。

### 4.10 系统管理

| 子模块 | 状态 |
|--------|------|
| 用户管理 | 维持一期（CRUD/搜索/详情/密码/状态），接入授权 `system.user` |
| 用户登录与 Token | 维持，见 4.8 认证部分 |
| 审计日志 | 维持一期（用户行为/系统事件/安全告警三类 + 条件筛选/导出 CSV） |
| 接口密钥管理 | 维持一期 |
| 告警管理 | 维持一期 |
| 系统设置 | 维持一期 |
| 资源管理 | **维持一期原样**（资源类型配置 CRUD、资源授权：用户-资源绑定，含三档资源范围与 6 种权限粒度）。V2 中授权判断以 RBAC 角色模型为准，资源管理子模块作为管理面保留，不做硬编码权限判断 |
| **角色管理（新增）** | 见 4.8，API 挂在本子模块下 |

### 4.11 平台架构与工程约定（源自 V1）

> 以下为 V1 项目说明书的工程性内容，V3 完整保留，作为实现参考基线。

#### 4.11.1 后端分层架构

每个业务模块统一结构（`src/modules/<module>/`）：

```
api.py          # 路由层：接收请求 → 调用Service → 封装ResponseSchema返回
service.py      # 业务层：业务逻辑 + 校验 → 调用Repository
repository.py   # 数据层：继承BaseRepository，提供特定查询方法
model.py        # ORM模型：继承BaseModel（自带 id/created_at/updated_at）
schema.py       # Pydantic模型：Create/Update/Read
```

核心基类：

- **BaseModel**：所有 ORM 模型继承，自带 `id`（BigInteger 自增主键）、`created_at`、`updated_at`。
- **BaseRepository[T]**：通用 CRUD（get_by_id / get_all / create / update / delete / delete_by_id）+ `get_page(offset, limit, keyword, search_fields)` 分页模糊搜索。
- **ResponseSchema / PageResult**：统一响应与分页结构（见第六节 API 设计）。

#### 4.11.2 认证机制（一期实现，V3 裁决基线）

1. **登录**：`POST /api/v1/auth/login`，提交 `{username, password, captcha_key, captcha_code}`；先验证验证码（Redis/fakeredis 存储，5分钟过期），再校验账号密码（bcrypt），成功返回 JWT（**30 分钟固定有效期**，HS256；V2 起载荷含 `roles` 列表）。
2. **接口鉴权**：`Depends(get_current_user)` 从 `Authorization: Bearer <token>` 提取 token，解码获取 `user_id`，查询数据库返回完整 User 对象（含角色信息，`lazy="selectin"` 立即加载）。
3. **验证码**：`GET /api/v1/captcha`，生成 4 位随机字符 + UUID key，存入 Redis（`captcha:{uuid}`，5分钟过期），返回 base64 图片 + key。

> **V3 裁决（D1）**：会话机制以**代码现状为基线**——JWT 30 分钟固定过期、`Authorization: Bearer` 传递、**本期不实现刷新/登出接口**（对应 `src/utils/jwt_utils.py` 现状）。V2 原文中「8位 token + Redis 存 JWT + 60 分钟滑动过期 + 刷新/登出」的表述与代码不符，**不作为基线**，降级为演进方向：若后续实现，另立版本需求（60 分钟滑动过期、token 刷新、登出吊销、修改密码/禁用账号/角色变更后的 token 吊销联动）。4.8 中「角色变更后既有 token 立即失效」的验收项（A-V2-05）依赖该演进实现，本期以「重新登录生效」为验收下限。

#### 4.11.3 前端架构

技术栈：

| 类别 | 技术 |
|------|------|
| 框架 | React 19 + TypeScript 5.9 |
| 构建 | Vite 7.x |
| 路由 | React Router v7 |
| UI | Shadcn UI (Radix UI) + Tailwind CSS v4 + Lucide 图标 |
| HTTP | 原生 fetch 封装 |

核心设计——**Mock/API 无缝切换**的数据服务层：

```
app/src/services/
├── config.ts       # USE_MOCK 开关 + API_BASE
├── <module>.ts     # export const xxxService = USE_MOCK ? mock : api
├── types/          # TypeScript 类型定义
├── mock/           # Mock 实现（带模拟延迟）
└── api/            # 真实 API 实现（调用 apiClient）
```

- `apiClient`：fetch 封装，自动注入 `Authorization: Bearer <token>`（localStorage），401 自动跳转 `/login`，业务错误码（`code !== 200`）抛出异常。
- `authService`：统一管理登录/登出/验证码（Mock 模式自生成验证码与 mock token）。
- 路由守卫：未登录重定向 `/login`；退出调用 `authService.logout()` 清除 token。

前端页面按模块组织于 `app/src/pages/<module>/`，统一经 `index.ts` 导出；列表页支持搜索、筛选、分页，详情页支持编辑、删除确认。完整路由清单见 `app/docs/00-架构总览.md`。

---

## 五、授权接入规范

所有接口实现时遵循：

- **鉴权前置**：未携带有效 token → 401；token 无效/过期/已失效 → 401（维持 V1）。
- **授权判定**：按 3.6 模型判定；不通过 → **403 + 业务错误码 14003（Forbidden）**，错误信息说明缺少哪个权限（如 `缺少权限: kb.delete`），便于前端提示与排查。
- **资源归属校验**：目标资源不属于该用户（经角色资源范围）可操作的租户 → 同样 403 + 14003。
- **审计**：授权通过的写操作与 403 拒绝事件均写入审计日志（用户行为类），记录 用户ID/时间戳/IP/请求摘要。

---

## 六、API 设计

### 6.1 通用契约（全平台统一）

响应格式：

```json
{ "code": 200, "message": "success", "data": { ... } }
```

分页响应：

```json
{ "code": 200, "message": "success", "data": { "items": [], "total": 100, "page": 1, "page_size": 20 } }
```

业务异常：HTTP 200 + 业务错误码（见第七节错误码表）；鉴权/授权类异常按第五节返回 401/403。

> 前端 `apiClient` 自动提取 `response.data`，后端返回上述结构即可。

### 6.2 一期已实现路由（`/api/v1` 前缀）

| 前缀 | 模块 | 关键接口 |
|------|------|---------|
| `/auth` | 认证 | `POST /login` |
| `/captcha` | 验证码 | `GET /`（获取）、`POST /`（验证） |
| `/users` | 用户 | CRUD、`GET /me`、`GET /search`、`PUT /{id}/roles`（V2） |
| `/roles` | 角色 | CRUD、`GET /search`、`PUT /{id}/permissions` |
| `/permissions` | 权限 | CRUD、`GET /search` |

### 6.3 RBAC 新增接口（V2 增量，挂系统管理，前缀 `/api/v1/`）

| 接口 | 方法 | 说明 |
|------|------|------|
| `/roles` | POST / PUT/`{id}` / DELETE/`{id}` | 角色 CRUD（内置角色 DELETE 拒绝） |
| `/roles` / `/roles/search` | GET | 角色列表（分页）/ 搜索（名称/描述模糊） |
| `/roles/{id}/permissions` | PUT | 角色配置权限：权限 code 列表 + resource_scope + scope_resource_ids |
| `/users/{id}/roles` | PUT | 为用户分配/取消角色（全量提交角色 ID 列表） |
| `/users/{id}/permissions` | GET | 查询用户有效权限（其所有角色权限合并结果 + 生效资源范围） |
| `/auth/login` | POST | 一期已有；响应 token 对应 JWT 载荷含 `roles`（code 列表） |

### 6.4 既有接口接入授权

一期全部业务接口（含 100+ 接口）维持原契约，实现时统一按第五节接入授权校验（权限码见 3.4，判定模型见 3.6），接口路径与请求/响应契约不变。完整接口清单见 `app/docs/10-API接口规范.md`。

---

## 七、错误码表

| 错误码 | HTTP 状态码 | 错误消息 | 触发场景 |
|--------|------------|---------|---------|
| 200 | 200 | 成功 | 请求成功（**V3 裁决**：成功码统一为 `code: 200`，与第六节响应示例一致；历史遗留的 `0` 成功码不再使用） |
| 14003 | 403 | Forbidden（附缺少权限码说明） | **V2 新增**：授权判定不通过 |
| 10001 | 401 | Unauthorized | 未认证/Token 无效（演进实现后含：角色变更后旧 token 失效，见第八节 A-V2-05 注） |
| 10002 | 404 | Resource not found | 资源不存在 |
| 10003 | 400 | Validation error | 参数校验失败 |
| 10004 | 409 | Conflict | 唯一键冲突 |
| 50001 | 500 | Internal server error | 未预期异常 |

> 实现参考：业务异常统一 `BizException(code, message)`，HTTP 200 + 业务码返回；401/403 按鉴权/授权规范返回对应 HTTP 状态码。

---

## 八、验收标准（V2 新增部分）

| 编号 | 验收项 |
|------|--------|
| A-V2-01 | 存量用户登录后默认具备「普通用户」角色，能对本租户 5 类资源执行 读/建/编/删/调用，行为与 V1 一致 |
| A-V2-02 | 存量用户未挂任何「系统操作」权限，调用角色管理/用户管理/资源管理接口返回 403 + 14003 |
| A-V2-03 | 创建自定义角色，授予 `kb.read` + 资源范围=指定资源 ID 列表，挂给某用户后：该用户只能读列表中知识库，读列表外知识库返回 403 |
| A-V2-04 | 租户管理员角色：本租户范围内全部 5 类资源操作 + 3 项系统操作均放行；越出本租户资源返回 403 |
| A-V2-05 | 用户角色被分配/取消后，其既有 token 立即失效（调用任意需鉴权接口返回 401），重新登录后生效 |
| A-V2-06 | 内置角色（租户管理员/普通用户）可被复制为新角色，不可被删除 |
| A-V2-07 | 查询用户有效权限接口返回其所有角色权限的并集，结果正确 |
| A-V2-08 | 智能助手：V2 交付物中无对应 API/数据模型，本节仅需求占位，不纳入验收 |

> **注（V3 裁决 D1）**：A-V2-05「角色变更后既有 token 立即失效」依赖会话演进能力（token 吊销联动），本期代码现状未实现该联动，验收下限为「角色变更后重新登录生效」；该演进实现后此项再按原表述验收。

一期 7 个业务模块 + 系统管理的验收以 V1 基线为准（已验收，维持）。

---

## 九、技术栈与环境

### 9.1 后端依赖（Python）

| 包 | 用途 |
|---|---|
| fastapi / uvicorn | Web 框架 / ASGI 服务器 |
| sqlalchemy / asyncmy | 异步 ORM / MySQL 驱动 |
| alembic | 数据库迁移 |
| pydantic / pydantic-settings | 数据校验 / 配置管理 |
| redis | 异步 Redis 客户端 |
| PyJWT / bcrypt | JWT 编解码 / 密码加密 |
| captcha + pillow | 图片验证码 |
| loguru | 日志 |

### 9.2 前端依赖（Node.js）

| 包 | 用途 |
|---|---|
| react / react-dom | UI 框架 |
| react-router-dom | 路由 |
| radix-ui / tailwindcss | UI 原语 / 原子 CSS |
| lucide-react | 图标 |
| vite / typescript | 构建 / 类型系统 |

### 9.3 环境配置（后端 `.env`）

```env
APP_NAME=辰光Agent
APP_ENV=dev
APP_DEBUG=true
DB_HOST=127.0.0.1
DB_PORT=3306
DB_USER=root
DB_PASSWORD=<your-db-password>
DB_NAME=chenguang
REDIS_HOST=localhost
REDIS_PORT=6379
REDIS_PASSWORD=<your-redis-password>
REDIS_DB=0
LOG_LEVEL=DEBUG
LOG_DIR=logs
```

> **注**：以上为本地开发示例值（占位符待替换）。本仓库为公开仓库，**禁止在文档或配置中提交真实凭据**；本地默认免 Docker（SQLite + fakeredis），上述 MySQL/Redis 仅在使用 `docker compose -f docker/docker-compose.yaml up -d` 启用真实服务时配置。演示账号 `admin` / `123456`（`init_data.py` 初始化，仅限本地演示）。

数据库连接串：`mysql+asyncmy://{user}:{password}@{host}:{port}/{db}?charset=utf8mb4`

### 9.4 启动方式

```bash
# 后端
conda create -n chenguang python=3.13 && conda activate chenguang
pip install -r requirements.txt
cp .env.example .env        # 填入 MySQL / Redis 连接信息
alembic upgrade head
uvicorn src.main:app --port 8080 --reload

# 前端
cd app
npm install
npm run dev                 # Mock 模式，http://localhost:5173
VITE_USE_MOCK=false VITE_API_BASE=http://localhost:8080/api npm run dev   # 真实后端
```

健康检查：后端 `GET http://localhost:8080/health`；前端访问 `http://localhost:5173`。

---

## 十、开发约定（源自 V1）

### 10.1 后端新增业务模块标准步骤

1. `src/modules/` 下创建模块目录
2. `model.py`（继承 `BaseModel`）
3. `schema.py`（XxxCreate / XxxUpdate / XxxRead）
4. `repository.py`（继承 `BaseRepository[Model]`，定义 `SEARCH_FIELDS`）
5. `service.py`（注入 Repository，实现业务逻辑）
6. `api.py`（路由 + `Depends` 注入 Service）
7. `src/main.py` 注册路由：`app.include_router(router, prefix="/api/v1")`
8. `alembic/env.py` 导入新模型
9. `alembic revision --autogenerate -m "xxx"` + `alembic upgrade head`

**V2 附加要求**：所有接口按第五节接入授权校验。

### 10.2 前端新增页面/服务标准步骤

- 新页面：`app/src/pages/<module>/` 创建组件 → `index.ts` 导出 → `App.tsx` 注册路由 → 需要时加入侧边栏菜单。
- 新服务接口：`types/<module>.ts` 定义类型 → `mock/<module>.ts` Mock 实现 → `api/<module>.ts` API 实现 → `<module>.ts` Mock/API 切换导出。
- 命名：页面组件 PascalCase，服务/类型文件 camelCase；路径别名 `@/` → `app/src/`。

---

## 十一、待实现功能清单（V1 时期快照，V3 整合时刷新注记）

> **注**：本节第 1–8 项及前端第 1–8 项（含 ✅ 标记）为 **V1 时期的状态快照**，整合时未逐项核实最新代码现状；各模块最新进度以 `src/modules/` 实际实现与仓库变更记录为准。新增项（后端第 9、10 项）为 V2/V3 时期确定。

### 后端待实现模块

以下模块前端 UI 和 Mock 数据已就绪，需要后端实现对应的 API → Service → Repository → Model：

1. **Agent 管理**：Agent CRUD、版本管理、启动/停止、发布、测试、监控
2. **模型管理**：模型 CRUD、供应商管理、连接测试
3. **Prompt 管理**：Prompt CRUD、版本管理、发布、测试
4. **知识库管理**：知识库 CRUD、文档上传/处理、分段管理、检索测试、重新索引
5. **工具管理**：工具注册/CRUD、测试、启用/禁用、调用日志
6. **对话日志**：对话列表/详情、标注、导出
7. **数据统计**：用量统计、费用分析、效果评估
8. **系统管理扩展**：API Key 管理、审计日志、告警规则、系统配置
9. **RBAC（V2 新增）**：roles/permissions 数据表 + 内置角色/存量用户数据迁移 + 授权判定中间件 + 用户有效权限查询 + token 失效联动（改密码/改状态/改角色；本期验收下限为「重新登录生效」，吊销联动实现见第 10 项）
10. **会话演进（V3 降级项，非本期）**：token 刷新/登出接口、60 分钟滑动过期、token 吊销联动（改密码/改状态/角色变更后既有 token 立即失效）（源自 V2 表述，经 D1 裁决不作为基线，另立版本需求）

### 前端待完善

1. ~~API 客户端增强（JWT 注入）~~ ✅
2. ~~登录页对接真实 `/api/v1/auth/login`~~ ✅
3. ~~路由守卫~~ ✅
4. ~~401 统一跳转登录~~ ✅
5. ~~用户管理页对接~~ ✅
6. ~~角色管理页对接~~ ✅
7. ~~权限管理页完整 CRUD~~ ✅
8. ~~业务模块页面（Agent/Prompt/Knowledge/Tool）对接新 API~~ ✅
9. **表单校验**：集成 React Hook Form + Zod
10. **图表集成**：集成 Recharts 展示趋势图
11. **（V2 新增）RBAC 管理界面**：角色管理、用户分配角色（基于现有 UI 规范扩展，另行排期）

---

## 十二、设计文档索引（源自 V1）

前端详细设计文档位于 `app/docs/`：

| 文件 | 内容 |
|------|------|
| `00-架构总览.md` | 系统架构、路由、技术栈、数据服务层设计、开发约定 |
| `01-工作台.md` | Dashboard 数据大盘设计 |
| `02-Agent管理.md` | Agent 全生命周期管理设计 |
| `03-模型管理.md` | 模型和供应商管理设计 |
| `04-Prompt管理.md` | Prompt 工程化管理设计 |
| `05-知识库管理.md` | RAG 知识库全流程设计 |
| `06-工具管理.md` | 工具注册和编排设计 |
| `07-对话日志.md` | 对话记录和链路追踪设计 |
| `08-数据统计.md` | 用量、费用、效果评估设计 |
| `09-系统管理.md` | 用户、角色、安全、审计设计 |
| `10-API接口规范.md` | 完整接口定义、Mock 层设计、切换方案 |

---

## 十三、变更记录（源自 V1）

### 2026-03-19 — 前端对接真实后端（认证 + 系统管理）

| 文件 | 变更内容 |
|------|---------|
| `app/src/services/api/client.ts` | 重写：自动注入 JWT token、401 自动跳转登录、业务错误码处理 |
| `app/src/services/api/auth.ts` | 新增：对接 `/api/v1/captcha`、`/api/v1/auth/login` |
| `app/src/services/mock/auth.ts` | 新增：Mock 认证服务（前端自生成验证码） |
| `app/src/services/auth.ts` | 新增：Mock/API 切换入口 |
| `app/src/services/api/system.ts` | 重写：对接真实后端用户/角色/权限 CRUD 接口 |
| `app/src/components/AuthGuard.tsx` | 新增：路由守卫，未登录跳转 `/login` |
| `app/src/pages/Login.tsx` | 重写：对接真实验证码图片 + 登录接口，Mock 模式兼容 |
| `app/src/pages/system/Users.tsx` | 重写：支持真实后端分页搜索、创建用户、分配角色 |
| `app/src/pages/system/Roles.tsx` | 重写：支持真实后端 CRUD、分配权限 |
| `app/src/layouts/DashboardLayout.tsx` | 更新：退出登录调用 `authService.logout()` |

接口对应关系：

| 功能 | 前端调用 | 后端接口 |
|------|---------|---------|
| 获取验证码 | `authService.getCaptcha()` | `GET /api/v1/captcha` |
| 用户登录 | `authService.login(...)` | `POST /api/v1/auth/login` |
| 用户列表（分页） | `getUsers(...)` | `GET /api/v1/users/search` |
| 创建用户 | `createUser(...)` | `POST /api/v1/users` |
| 删除用户 | `deleteUser(id)` | `DELETE /api/v1/users/{id}` |
| 分配用户角色 | `assignUserRoles(...)` | `PUT /api/v1/users/{id}/roles` |
| 角色 CRUD | `getRoles/createRole/updateRole/deleteRole` | `GET/POST/PUT/DELETE /api/v1/roles` |
| 分配角色权限 | `assignRolePermissions(...)` | `PUT /api/v1/roles/{id}/permissions` |
| 权限 CRUD | `getPermissions/createPermission/...` | `GET/POST/PUT/DELETE /api/v1/permissions` |

### 2026-03-20 — 业务模块页面全面对接新 API 类型

| 文件 | 变更内容 |
|------|---------|
| `app/src/pages/agent/Create.tsx` | 重写：创建/编辑模式，snake_case 字段，数据回填 |
| `app/src/pages/agent/Detail.tsx` | 重写：`AgentRead` 类型，版本历史内嵌 |
| `app/src/pages/agent/Versions.tsx` | 重写：`getAgentVersions` + `rollbackAgent`，支持回滚 |
| `app/src/pages/prompt/Create.tsx` | 重写：创建/编辑/发布，变量管理 + 预览 |
| `app/src/pages/prompt/Versions.tsx` | 重写：`getPromptVersions` + `rollbackPrompt` |
| `app/src/pages/knowledge/Create.tsx` | 重写：`createKnowledgeBase`，创建后跳转详情 |
| `app/src/pages/tool/Create.tsx` | 重写：`createTool`，自动生成 `function_definition` |
| `app/src/pages/tool/Detail.tsx` | 重写：`ToolRead` 类型，JSON 参数测试 |

关键变化：页面类型统一改用各模块 API 服务导出；字段名全部 snake_case；Agent/Prompt 版本页支持真实回滚；Tool Detail 支持 JSON 参数测试。

### 2026-03-19（二）— 用户/角色/权限分页 + 权限管理完整页面

| 文件 | 变更内容 |
|------|---------|
| `app/src/components/Pagination.tsx` | 新增：通用分页组件（省略号、页码跳转） |
| `app/src/pages/system/Users.tsx` / `Roles.tsx` | 重写：加入分页（PAGE_SIZE=10），搜索重置页码 |
| `app/src/pages/system/Permissions.tsx` | 新增：权限完整 CRUD（分页、模块分类标签、弹窗） |
| `app/src/App.tsx` / `DashboardLayout.tsx` | 注册 `/system/permissions` 路由与菜单 |
| `app/src/services/mock/system.ts` / `data/system.ts` | 新增分页与权限 Mock（25 条 `mockPermissions`） |

权限页面功能：列表（模块标签颜色区分、code 格式展示）、关键词搜索、创建（编码建议 `模块:操作`）、编辑（编码不可改）、删除（二次确认 + 影响范围提示）、统计卡片。

### 2026-03-20（二）— 知识库管理完整功能（MinIO + 配置 + 分段预览）

| 文件 | 变更内容 |
|------|---------|
| `app/src/services/api/knowledge.ts` | 扩展：分段策略/检索策略字段、`minio_path`、`KnowledgeBaseConfig`、`RetrievalTestResult`；新增 `updateKnowledgeBaseConfig`、`retryDocument`、`getDocumentSegments`、`testRetrieval` |
| `app/src/pages/knowledge/Create.tsx` | 重写：左右两栏（基本信息+Embedding / 分段策略+检索策略） |
| `app/src/pages/knowledge/Detail.tsx` | 重写：文档管理 Tab（分页+Sheet 分段预览）、概览、可编辑配置 |
| `app/src/pages/knowledge/Documents.tsx` / `Segments.tsx` | 重写：分页、Sheet 抽屉、失败重试、按文档过滤 |
| `app/src/pages/knowledge/Test.tsx` | 重写：左右两栏，调用真实 `testRetrieval` |
| `app/docs/知识库后端开发流程.md` | 新增：后端开发流程（MinIO、异步分段、pgvector） |

新增 API 接口：

| 接口 | 说明 |
|------|------|
| `PUT /knowledge-bases/{id}/config` | 更新分段策略/检索策略配置 |
| `POST /knowledge-bases/{kb_id}/documents/{doc_id}/retry` | 重试失败文档 |
| `GET /knowledge-bases/{kb_id}/documents/{doc_id}/segments` | 按文档查询分段 |
| `GET /knowledge-bases/{kb_id}/segments?document_id=` | 按文档过滤分段 |
| `POST /knowledge-bases/{kb_id}/retrieval-test` | 检索测试 |

---

## 十四、文档取代声明

| 文档 | 状态 |
|------|------|
| `docs/PROJECT_SPEC.md`（V1） | **已被本文档取代**（核心内容已并入各章节；V1 原文中的完整目录结构树、前端类型定义速查（V1 第五节 5.2）、完整前端路由表（V1 第四节 4.3）等工程性细节**未并入**，以 V1 原文、`CLAUDE.md`/`AGENTS.md` 及 `app/docs/` 为准；原文件保留仅供历史追溯） |
| `docs/prd/PROJECT_SPEC_V2.md`（V2） | **已被本文档取代**（RBAC/智能助手需求已并入第三~八节；V2 中会话机制「8位 token + 60 分钟滑动过期 + 刷新/登出」表述经 D1 裁决不作为基线） |
| `docs/prd/PROJECT_SPEC_V3.md`（本文档） | ✅ 当前需求基线 |
