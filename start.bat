@echo off
chcp 936 >nul 2>nul
setlocal EnableDelayedExpansion
cd /d "%~dp0"

set "ROOT=%CD%"
set "PY=%ROOT%\.venv\Scripts\python.exe"
REM 让 Python 输出与控制台代码页一致，避免中文提示乱码
set "PYTHONIOENCODING=gbk"

echo ================================================
echo   辰光 Agent 平台 - 一键启动
echo   数据库: SQLite    缓存: fakeredis  (无需 Docker)
echo ================================================
echo.

REM ==================== 1. Python 环境 ====================
echo [1/5] 检查 Python 环境 ...
set "SYS_PY="
where python >nul 2>&1
if not errorlevel 1 (
    set "SYS_PY=python"
) else (
    where py >nul 2>&1
    if not errorlevel 1 set "SYS_PY=py -3"
)

if not defined SYS_PY (
    echo.
    echo [错误] 未检测到 Python。请安装 Python 3.10 及以上版本，
    echo        安装时务必勾选 "Add Python to PATH"。
    echo.
    pause
    exit /b 1
)

REM 健壮性检查：不能只看 python.exe 文件是否存在，必须实际运行验证。
REM 项目被移动/复制到新电脑后，.venv\pyvenv.cfg 常仍指向旧机器的 Python 路径，
REM 此时 python.exe 文件在、但一运行就报 "did not find executable"，是本项目最常见的启动失败原因。
set "PY_OK=0"
if exist "%PY%" (
    "%PY%" -c "import sys" >nul 2>&1
    if not errorlevel 1 set "PY_OK=1"
)

if "!PY_OK!"=="1" goto venv_ok

REM ---------- 虚拟环境不可用：先就地修复 pyvenv.cfg（保留已装依赖，无需联网重装） ----------
echo       虚拟环境异常，正在自动修复 ...
if not exist "%ROOT%\.venv\pyvenv.cfg" goto venv_rebuild
%SYS_PY% -c "import sys;p='.venv/pyvenv.cfg';e=sys.executable;h=sys.base_prefix;L=open(p,encoding='utf-8').read().splitlines();O=[('home = '+h if x.startswith('home') else 'executable = '+e if x.startswith('executable') else 'command = '+e+' -m venv .venv' if x.startswith('command') else x) for x in L];open(p,'w',encoding='utf-8',newline='\n').write('\n'.join(O)+'\n')" >nul 2>&1
set "PY_OK=0"
if exist "%PY%" (
    "%PY%" -c "import sys" >nul 2>&1
    if not errorlevel 1 set "PY_OK=1"
)
if "!PY_OK!"=="1" goto venv_ok

REM ---------- 就地修复无效：删除损坏环境并重建 ----------
:venv_rebuild
echo       就地修复无效，正在重建 .venv ...
if exist "%ROOT%\.venv" rmdir /s /q "%ROOT%\.venv"
%SYS_PY% -m venv .venv
if errorlevel 1 goto venv_fail
set "PY_OK=0"
if exist "%PY%" (
    "%PY%" -c "import sys" >nul 2>&1
    if not errorlevel 1 set "PY_OK=1"
)
if "!PY_OK!"=="1" goto venv_ok

:venv_fail
echo.
echo [错误] 虚拟环境创建/修复失败。请确认 Python 安装完整后重试。
echo        也可手动删除项目根目录下的 .venv 文件夹，再重新运行本脚本。
echo.
pause
exit /b 1

:venv_ok
echo       虚拟环境已就绪

REM ==================== 2. 后端依赖 ====================
echo [2/5] 检查后端依赖 ...
"%PY%" -c "import fastapi, uvicorn, aiosqlite, fakeredis, alembic, sqlalchemy" >nul 2>&1
if errorlevel 1 (
    echo       正在安装后端依赖，首次运行可能需要几分钟 ...
    "%PY%" -m pip install -r requirements.txt
    if errorlevel 1 (
        echo.
        echo [错误] 依赖安装失败。可尝试切换国内镜像源后重试：
        echo        pip config set global.index-url https://pypi.tuna.tsinghua.edu.cn/simple
        echo.
        pause
        exit /b 1
    )
)
echo       依赖检查通过

REM ==================== 3. 数据库 ====================
echo [3/5] 准备数据库 ...
"%PY%" bootstrap_db.py
if errorlevel 1 (
    echo.
    echo [错误] 数据库初始化失败，请查看上方日志。
    pause
    exit /b 1
)

REM ==================== 4. 前端依赖 ====================
echo [4/5] 检查前端依赖 ...
if not exist "%ROOT%\app\node_modules" (
    echo       首次运行，正在安装 npm 依赖，请耐心等待 ...
    pushd "%ROOT%\app"
    call npm.cmd install
    popd
    if errorlevel 1 (
        echo.
        echo [错误] npm 依赖安装失败，请确认已安装 Node.js 18 及以上版本。
        pause
        exit /b 1
    )
) else (
    echo       前端依赖已就绪
)

REM ==================== 5. 启动服务 ====================
echo [5/5] 启动服务 ...

call :port_busy 8080
if "!BUSY!"=="1" (
    echo       端口 8080 已被占用，跳过后端启动（可能已在运行）
) else (
    start "辰光Agent-后端 8080" cmd /k "cd /d ""%ROOT%"" && ""%PY%"" -m uvicorn src.main:app --host 127.0.0.1 --port 8080"
    echo       后端启动中 ...
)

call :port_busy 5173
if "!BUSY!"=="1" (
    echo       端口 5173 已被占用，跳过前端启动（可能已在运行）
) else (
    start "辰光Agent-前端 5173" cmd /k "cd /d ""%ROOT%\app"" && npm.cmd run dev"
    echo       前端启动中 ...
)

echo.
echo       等待服务就绪 ...
"%PY%" wait_ready.py 120
set "READY=!ERRORLEVEL!"

echo.
echo ================================================
echo   后端 API 文档: http://localhost:8080/docs
echo   健康检查:      http://localhost:8080/health
echo   前端界面:      http://localhost:5173
echo   默认账号:      admin / 123456
echo.
REM 登录页是纯前端路由，只要前端起来了就能显示。因此无论就绪检测结果如何，
REM 都主动打开登录页，避免出现"服务未完全就绪就不弹浏览器、看不到登录页"的情况。
if "!READY!"=="0" (
    echo   启动完成，正在打开登录页 ...
) else (
    echo   部分服务就绪较慢，先打开登录页；若登录失败请稍候刷新重试。
)
start "" "http://localhost:5173/login"
echo.
echo   停止服务：直接关闭对应的命令行窗口即可
echo ================================================
echo.
pause
exit /b 0

REM ==================== 子程序：检测端口占用 ====================
:port_busy
set "BUSY=0"
netstat -ano | findstr /R /C:":%~1 .*LISTENING" >nul 2>&1
if not errorlevel 1 set "BUSY=1"
exit /b 0
