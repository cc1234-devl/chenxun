# 系统架构 设计计划书

> **For agentic workers:** 本计划书为**纯文档计划书**——不编写任何实现代码，全部任务产出均为设计文档内容。步骤用 `- [ ]` 勾选检查单跟踪，验收方式为人工核对检查单而非运行测试。

**Goal:** 为辰光 Agent 平台 V2（RBAC 新增 + 智能助手预留）编写系统架构设计文档，锁定前后端分离的技术架构、模块划分与 RBAC 集成点。

**Architecture:** 前后端分离：前端 React 19 + TypeScript + Vite（仅 PC 端，无移动端/鸿蒙/小程序）；后端 Python 3.13 + FastAPI（异步）+ SQLAlchemy + Pydantic，数据落 MySQL，缓存 Redis，迁移 Alembic，部署 Docker Compose。RBAC 作为横切能力嵌入后端统一鉴权/授权链路，不引入新组件。

**Tech Stack:** Python 3.13 / FastAPI / SQLAlchemy(async) / Pydantic / MySQL / Redis / Alembic / Docker Compose；React 19 / TypeScript / Vite / Shadcn UI / Tailwind v4。

**Spec:** `docs/prd/PROJECT_SPEC_V2.md`（需求 V2，权威）；`docs/PROJECT_SPEC.md`（项目说明书 V1 基线，维持有效）；现有代码结构参照 `src/` 与 `app/`。

## Global Constraints

- 前端仅 PC：不设计移动端、鸿蒙、Android、iOS、微信小程序的任何界面与适配（用户明确定稿）。
- 后端技术栈锁定 Python + FastAPI + SQLAlchemy + Pydantic（用户明确定稿），RBAC 不引入新组件（PRD 第十节）。
- 智能助手本期**仅需求占位**：无 API、无数据模型、不接入界面（PRD 4.9 / 第五节非目标）。
- 不设平台级超管 / 跨租户角色；角色全部挂租户维度（PRD 3.2 / 第五节）。
- SSO / OAuth2 / LDAP 等外部身份源不做（PRD 第五节）。
- 认证机制 V2 维持 V1：账号密码 + 8位 token + Redis 存 JWT + 60分钟滑动过期 + 刷新/登出；V2 仅调整 JWT 载荷新增 `roles`（角色 code 列表）字段（PRD 4.8）。
- 错误码契约：授权不通过 → HTTP 403 + 业务码 14003，错误信息说明缺少的权限码（PRD 第七节 / 第九节）。
- API 统一前缀 `/api/v1/`，统一响应 `{"code", "message", "data"}`（PRD 6.1 / 项目说明书 6.1）。
- 数据表新增/变更一律走 Alembic 迁移（PRD 第十节）。
- 交付物全部为 Markdown 文档（含内嵌 Mermaid 图），存入 `docs/design/`，**不产出实现代码**。

## Review Focus

- 「未携带有效 token 与 token 无效/过期/已失效」两种 401 场景在架构文档中是否被区分描述（PRD 第七节要求前者 401、后者维持 V1 401）。
- 「角色被分配/取消后既有 token 立即失效」（PRD 4.8 / 验收 A-V2-05）是否写进了认证链路的架构设计（这是 V2 新增的 token 失效触发条件，最易被遗漏）。
- 「403 拒绝事件也写审计日志」（PRD 第七节审计条款）是否在中间件/拦截器分层中有所归属。
- 跨租户资源越权（A-V2-04：租户管理员越出本租户资源返回 403）在授权判定架构中的落点是否明确。
- 既有 100+ V1 接口「统一接入授权」是否给出了不改接口的集成方式（如 FastAPI 依赖注入），而非逐一改造。

---

## 交付物

- `docs/design/系统架构设计-V2.md`（本计划书各任务章节的汇总成稿）
- **本期交付边界（已定稿）**：本期仅交付计划书本身；上述成稿文档由后续会话按本计划执行，届时重新走审核流程。

---

### Task 1: 架构总览章节（部署拓扑 + 分层架构）

**Files:**
- Create: `docs/design/系统架构设计-V2.md`（本文档）
- 章节: `## 一、架构总览`

**Interfaces:**
- Produces: 术语「前端层 / API 层 / 业务层 / 数据层 / 缓存」命名约定，后续章节统一引用。

- [ ] **Step 1: 写部署拓扑图**

用 Mermaid `flowchart` 画一张部署拓扑：浏览器(PC) → 静态资源(前端构建产物) + `/api/v1/*`(REST) → FastAPI(8080) → MySQL / Redis；Docker Compose 编排边界框出。标注「仅 PC 端，无移动端/小程序入口」。

- [ ] **Step 2: 写后端分层图**

Mermaid `flowchart`（subgraph 分层）：`api.py(路由) → service.py(业务) → repository.py(数据) → ORM/DB`，横切：`middlewares(请求日志/审计) → core/deps(鉴权注入 get_current_user) → core/exceptions(全局异常→错误码表)`。每层标注对应目录（`src/modules/<m>/`、`src/core/`、`src/infra/`）。

- [ ] **Step 3: 写全局约束对照**

用表格把 Global Constraints 逐条映射到架构决策（哪条约束由哪张图/哪段设计承载），确保 PRD 非目标（第五节 6 条）全部出现「不做」标记。

- [ ] **Step 4: 验收检查单**

- [ ] 图中无移动端/小程序组件；Docker Compose 边界清晰
- [ ] 分层图与现有 `src/` 目录结构一致（模块统一结构 5 文件：api/service/repository/model/schema）
- [ ] 检查单三项齐全且可勾选通过

---

### Task 2: 后端模块划分与 RBAC 集成章节

**Files:**
- 章节: `## 二、后端模块划分`
- 参照: `src/modules/` 现状（auth/captcha/user/role/permission/provider/agent/model/prompt/knowledge/tool，共 11 个模块目录）

**Interfaces:**
- Consumes: Task 1 的分层命名。
- Produces: 模块清单表（模块名 ↔ 权限码族 ↔ 状态「V1 已验收/V2 新增」），供 Task 4（UI 计划）与数据库计划引用。

- [ ] **Step 1: 写模块清单表**

列：模块目录 | 职责 | 权限码族（agent.*/model.*/prompt.*/kb.*/tool.*/system.*）| 状态。覆盖 8 个 V1 业务模块（Agent/模型/Prompt/知识库/工具/对话日志/数据分析/系统管理）+ V2 的 RBAC 授权。对话日志与数据分析标注「读权限归入 agent.read」（PRD 4.6/4.7）；**`provider` 目录归入 `model.*` 管理域**（PRD 4.2：provider 归入 model.* 管理域，不单设 provider.* 码族）——清单须列全 11 个目录，provider 行的权限码族填 `model.*`。

- [ ] **Step 2: 写 RBAC 横切集成设计**

描述统一授权依赖注入：`Depends(require_permission("kb.delete"))` 风格（签名与行为描述，不写实现代码）——① 解析 Bearer token → 401(10001)；② 加载用户全部角色权限并集 + 资源范围 → 判定 3.5 模型；③ 不通过 403(14003)+「缺少权限: xxx」；④ 通过的写操作与 403 事件写审计日志（用户行为类，记录 用户ID/时间戳/IP/请求摘要）。强调「接口路径与请求/响应契约不变」（PRD 6.2）。

- [ ] **Step 3: 写 token 失效触发条件矩阵**

表格：触发条件（改密码 V1 / 改状态 V1 / **角色分配或取消 V2 新增**）→ 机制（Redis 中 JWT 会话标记失效）→ 表现（既有 token 调用任意需鉴权接口 401，重新登录生效）。对应验收 A-V2-05。

- [ ] **Step 4: 验收检查单**

- [ ] 模块清单覆盖 PRD 第四节全部子模块；权限码族与 PRD 3.3 的 28 条（25 资源 + 3 系统）一致
- [ ] 403 错误信息含缺失权限码说明（对齐 PRD 第七节示例 `缺少权限: kb.delete`）
- [ ] token 失效矩阵包含「角色变更」行，且标注 V2 新增

---

### Task 3: 前端架构章节（React PC）

**Files:**
- 章节: `## 三、前端架构`
- 参照: `app/src/`（services Mock/API 双实现切换、apiClient 注入 Bearer token、401 跳登录、AuthGuard 路由守卫）

**Interfaces:**
- Consumes: Task 2 的 token 行为（401 语义、token 失效矩阵）。
- Produces: 前端「权限感知」约定——登录后拉取 `GET /users/{id}/permissions` 有效权限清单，菜单/按钮按权限码显隐；403 时前端按 14003 展示「缺少权限: xxx」提示。

- [ ] **Step 1: 写前端分层**

Mermaid `flowchart`：页面组件(pages/<module>) → service 层（`USE_MOCK` 切换 mock/api，维持现状）→ apiClient(fetch 封装，自动注入 Bearer、401 跳 /login、code≠200 抛错) → `/api/v1/*`。标注 PC-only（无响应式移动断点要求、无小程序）。

- [ ] **Step 2: 写 RBAC 前端集成点**

描述：① 登录后存储 token + 拉取有效权限清单（`roles`/`permissions`）；② 路由守卫扩展：除未登录跳 /login 外，无对应权限码的菜单项隐藏、操作按钮禁用（管理界面属后续前端开发范围，PRD 第二节——此处只定接口契约，不画页面，页面在 UI设计 计划书中）；③ 403/14003 的统一 toast 提示规则。

- [ ] **Step 3: 写前后端契约摘要**

表格：响应包体 `{"code","message","data"}`、分页 `{"items","total","page","page_size"}`、token 头 `Authorization: Bearer`、错误码表（PRD 第九节 7 条）摘录，供两个端计划书共用引用。

- [ ] **Step 4: 验收检查单**

- [ ] 前端章节无移动端/小程序/鸿蒙设计
- [ ] 403 提示含缺失权限码（与后端 14003 文案一致）
- [ ] 契约摘要 7 个错误码与 PRD 第九节逐条一致

---

### Task 4: 智能助手预留章节（占位设计）

**Files:**
- 章节: `## 四、智能助手（预留）`

**Interfaces:**
- Produces: 助手未来 5 项能力清单 + 权限继承约束描述，作为下一版本需求占位。

- [ ] **Step 1: 写占位章节**

逐条转写 PRD 4.9：定位（面向平台使用者的自然语言助手 + 3 个示例场景）、5 项核心能力（意图识别映射、function calling 执行、**权限继承——助手全程受该用户 RBAC 约束，不能做用户没权限的事，产出资源归属用户所在租户**、多轮上下文、结构化回显）。明确标注「本期无 API / 无数据模型 / 不接入界面」，验收 A-V2-08 对应。

- [ ] **Step 2: 验收检查单**

- [ ] 章节中不出现任何 API 路径、表名或前端路由（保持占位性质）
- [ ] 「权限继承」约束原文保留（评审重点）

---

### Task 5: 文档成稿与索引

**Files:**
- Create: `docs/design/系统架构设计-V2.md` 成稿（合并 Task 1-4 章节）

- [ ] **Step 1: 汇总成稿**

加文档头（版本、日期、关联 spec 路径）、各章节按 Task 顺序拼接，检查 Mermaid 语法（GitHub 可渲染）。

- [ ] **Step 2: 全局自查**

对照 Spec「自审检查单」：① PRD 一~十节每节能指到文档章节；② 全部 Global Constraints 落地；③ 五个 Review Focus 场景各有一处设计承载；④ 与 `docs/design/数据库设计-plan.md`、`docs/design/UI设计-plan.md` 中引用的术语一致（模块名、权限码族、错误码）。

- [ ] **Step 3: 提交说明**

文档提交统一由外层 `rongchuang-review-commit-push` 流程负责（commit 消息由用户指定），本计划书不预设提交步骤与提交信息。
