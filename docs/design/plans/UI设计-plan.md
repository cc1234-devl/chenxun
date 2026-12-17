# UI 设计（静态原型）计划书

> **For agentic workers:** 本计划书为**纯文档计划书**——不编写实现代码，产出为静态原型文档说明与页面结构定义。任务以检查单跟踪，验收为人工核对。

**Goal:** 基于既有 `docs/ui/v1~v9` 静态 HTML 原型体系，编写 V2 的 UI 设计计划书：新增 RBAC 相关静态原型页（角色管理、用户分配角色）的页面结构文档，并给出原型扩展规范，供前端后续开发参照。

**Architecture:** 沿用现有「HTML + CSS + 内联 JS 静态原型」体系（`docs/ui/` 下 v1_dashboard ~ v9_system，v9 为系统管理页）与 `docs/design/ui/ChenguangAgentDesign.md` 设计系统（配色 #2C3E50/#EFA47F/#1ABC9C，Inter + Playfair Display，卡片圆角 4px、侧栏 240px）。V2 只扩展不重建：新增原型页挂 v9 系统管理之下（`v10_system_roles.html` 占位），并修订 `ChenguangAgentDesign.md` 补充 RBAC 交互说明。

**Tech Stack:** 静态 HTML + CSS + 原生 JavaScript（无框架）；React 19 PC 端为后续开发目标（见 `docs/design/plans/系统架构-plan.md`），本期原型不产出 React 代码。

**Spec:** `docs/prd/PROJECT_SPEC_V2.md`（PRD 4.8 RBAC 功能表、4.10 系统管理表）；`docs/ui/`（v1~v9 静态 HTML 原型 + `ChenguangAgentPrototype.json`）与 `docs/design/ui/ChenguangAgentDesign.md`（设计系统文档，注意位于 design/ui 下）；`docs/design/plans/系统架构-plan.md` Task 2 的模块清单表（权限码族命名）。

## Global Constraints

- 原型仅 PC 端 12 栅格，不设计移动端断点/小程序版（用户定稿）。
- 原型为静态演示：JS 只做本地交互（搜索过滤、分页视觉、弹窗），不调用任何真实 API；数据用中文 Mock 内容，列表页默认 15~20 条（沿用现有原型约定）。**例外**：角色管理页（v10）为短枚举页（内置 2 条 + 自定义若干），Mock 角色 6~8 条即可，不适用 15~20 条下限——执行时以本节豁免为准。
- 视觉遵循设计系统：主色 #2C3E50、强调 #EFA47F、卡片圆角 4px、表格行交替 #F9F9F9、删除用红色文本无背景。
- RBAC 页面字段以 PRD 3.2/3.3 为准：角色（name 租户内唯一、code、description、resource_scope 三档、scope_resource_ids、builtin）、权限目录 28 条（25 资源 + 3 系统）。
- 内置角色（tenant_admin / regular_user）在角色列表中显示「内置」徽标，删除按钮禁用（PRD 3.2 / 验收 A-V2-06）。
- 资源范围三档文案统一：1=全局、2=当前租户、3=指定资源 ID 列表（PRD 3.2）。
- 智能助手本期无界面（PRD 第二节 / 4.9）——原型中不出现助手页面。
- 交付物为文档 + 静态 HTML 文件，存入 `docs/design/plans/`（本计划书）与 `docs/ui/`（新增原型），不写 React/TS 实现代码。

## Review Focus

- 「角色配置权限」交互：勾选 28 条权限 + 选择资源范围三档 + scope_resource_ids 列表编辑，三者在同一页面的信息架构是否清晰（最易做成一锅粥）。
- 资源范围 = 3（指定 ID 列表）时的输入形态（PRD 3.2 为 JSON 数组 text 字段）——原型应给可视化选择器而非裸 JSON 输入框。
- 用户分配角色弹窗中「全量提交角色 ID 列表」（PRD 6.1 PUT /users/{id}/roles）的语义如何在 UI 上表达（勾选框组 = 全量），避免用户误解为增量。
- 权限继承提示：普通用户角色无 system.* 权限（A-V2-02）——角色编辑页是否对内置角色展示只读态/不可改权限的视觉。
- 403 场景的界面兜底（无权限时进入详情页）：现有 9 个原型均未覆盖，本期是否至少在工作台/系统管理页加一处「权限不足」空态示例。

---

## 交付物

- `docs/design/plans/UI设计-plan.md`（本文档）
- 新增静态原型（后续执行时产出，本计划书只定义其结构与内容规格）：`docs/ui/v10_system_roles.html`、`docs/ui/v11_system_users_assign_role.html`
- 修订：`docs/design/ui/ChenguangAgentDesign.md`（追加 RBAC 交互小节）
- **本期交付边界（已定稿）**：本期仅交付计划书本身；上述原型/文档修订由后续会话按本计划执行，届时重新走审核流程。

---

### Task 1: 角色管理页原型规格（v10）

**Files:**
- Create（规格先行）: `docs/ui/v10_system_roles.html`
- 参照: `docs/ui/v9_system.html`（系统管理页版式）、`ChenguangAgentDesign.md` 交互细节表

**Interfaces:**
- Consumes: 系统架构计划 Task 2 的权限码族表（28 条）；PRD 6.1 角色接口（CRUD + /search + PUT {id}/permissions）。
- Produces: 页面区块清单（供 Task 2 用户页与交互文档复用版式）。

- [ ] **Step 1: 定义页面区块**

按现有系统管理页版式拆区块：① 页头（标题 + 搜索框[名称/描述模糊，对应 GET /roles/search] + 分页[默认 20/页]）② 角色列表表格（列：ID/名称/编码/描述/资源范围徽标/内置徽标/用户数/操作[编辑、配置权限、复制、删除]）③ 操作列规则：内置角色删除按钮禁用 + tooltip「内置角色不可删除」；复制生成新角色草稿。

- [ ] **Step 2: 定义「角色配置权限」弹窗结构**

左侧：28 条权限按 6 组分组勾选（Agent/模型/Prompt/知识库/工具各 5 操作 + 系统 3 条），组头可整组勾选；右侧：资源范围单选（全局/当前租户/指定资源 ID 列表）+ 选「指定」时出现资源选择器（按资源类型筛选 + 多选列表，视觉为可加删的 tag，非裸 JSON）。标注提交语义 = PUT /roles/{id}/permissions（权限 code 列表 + resource_scope + scope_resource_ids 全量）。

- [ ] **Step 3: 写 Mock 数据规格**

角色 6~8 条（含 2 条内置：tenant_admin 租户管理员/当前租户/系统操作齐全；regular_user 普通用户/当前租户/25 条资源权限无 system.*；4 条自定义含 1 条「指定资源 ID 列表」范围示例），权限组数据与 PRD 3.3 的 code 逐字一致。

- [ ] **Step 4: 验收检查单**

- [ ] 内置角色两行有「内置」徽标且删除禁用（对齐 A-V2-06）
- [ ] 28 条权限 code 与 PRD 3.3 表逐条一致，无错别字
- [ ] 资源范围三档文案与 PRD 3.2 一致；「指定」档位有可视化选择器

---

### Task 2: 用户分配角色页规格（v11）

**Files:**
- Create（规格先行）: `docs/ui/v11_system_users_assign_role.html`
- 参照: `docs/ui/v9_system.html` 用户管理区块、`app/src/pages/system/Users.tsx` 既有对接字段

**Interfaces:**
- Consumes: Task 1 的角色区块规格；PRD 6.1 PUT /users/{id}/roles（全量提交角色 ID 列表）、GET /users/{id}/permissions（有效权限查询）。
- Produces: 「全量提交」交互约定，写入修订后的设计文档。

- [ ] **Step 1: 定义分配角色弹窗**

用户详情/行操作 → 「分配角色」弹窗：复选框组列出全部角色（名称 + 资源范围摘要徽标），勾选 = 该用户最终角色集合（全量语义，弹窗脚注说明「保存即以此勾选为准，未勾选即取消」）。保存后展示「该用户有效权限将更新为所选角色权限并集」提示。

- [ ] **Step 2: 定义「有效权限」查看区块**

用户详情页加「有效权限」Tab 或抽屉：调 GET /users/{id}/permissions 结果——按 6 组列出的权限清单 + 生效资源范围（多角色并集后的范围说明文案，对齐 A-V2-07「所有角色权限并集」）。

- [ ] **Step 3: 写角色变更提示语**

全局 toast 文案规格：角色被分配/取消后，提示「该用户既有 token 已失效，需重新登录生效」（PRD 4.8 / A-V2-05），写进原型 JS 注释与交互说明。

- [ ] **Step 4: 验收检查单**

- [ ] 弹窗勾选语义为全量（与 PUT 契约一致）
- [ ] 有效权限展示 = 并集（非逐角色分列）
- [ ] token 失效提示文案存在且措辞与 PRD 一致

---

### Task 3: 修订设计文档 ChenguangAgentDesign.md

**Files:**
- Modify: `docs/design/ui/ChenguangAgentDesign.md`

**Interfaces:**
- Consumes: Task 1/2 全部规格。

- [ ] **Step 1: 追加「RBAC 交互」小节**

在「交互细节」表后新增小节：角色管理页/配置权限弹窗/分配角色弹窗/有效权限查看 的交互条目（悬停、确认弹窗、范围选择联动），沿用现有表格样式。

- [ ] **Step 2: 追加「权限不足空态」小节**

定义 403/无权限空态视觉：插图 + 「您没有 xxx 权限」文案 + 「申请权限」按钮（占位），本期仅定义规范不实现页面。

- [ ] **Step 3: 验收检查单**

- [ ] 新增小节与既有章节风格、配色引用一致
- [ ] 无移动端/小程序内容混入

---

### Task 4: 文档成稿与索引

**Files:**
- Create: `docs/design/plans/UI设计-plan.md` 成稿（合并各 Task 规格）

- [ ] **Step 1: 汇总**

文档头（版本/日期/关联文档路径）+ Task 1~3 内容；原型页清单表（v10/v11 路径、状态「规格已定/待实现」）。

- [ ] **Step 2: 全局自查**

① 对照 PRD 4.8 授权功能表 5 项（角色管理/配置权限/用户分配/有效权限查询/授权判定），前 4 项各有 UI 承载，授权判定为后端行为无需界面；② Global Constraints 逐条落点明确；③ 28 权限 code、三档范围文案、内置角色规则与系统架构计划术语一致；④ Review Focus 5 项各有设计承载。

- [ ] **Step 3: 提交说明**

文档提交统一由外层 `rongchuang-review-commit-push` 流程负责（commit 消息由用户指定），本计划书不预设提交步骤与提交信息。
