@echo off
setlocal
title mpv 配置一键部署

rem ============================================================
rem  mpv-config 一键部署脚本（Windows）
rem  来源: https://github.com/pklwj/mpv-config   main 分支
rem
rem  用法:
rem    mpv-deploy.cmd                双击运行；脚本旁边有 mpv.exe 就直接用它，
rem                                  否则提示把 mpv 文件夹拖进来
rem    mpv-deploy.cmd <mpv目录>      指定目标目录（需包含 mpv.exe）
rem    mpv-deploy.cmd <mpv目录> -y   跳过确认，适合自动化（-y 放前面也行）
rem
rem  环境变量:
rem    MPV_CONFIG_SRC=<本地仓库目录> 离线部署，直接从本地拷，不联网
rem
rem  行为:
rem    1. 现有 portable_config 改名为 portable_config.bak-时间戳（不删除）
rem    2. 拷入仓库配置（不含 .git / linux / README.md / deploy.cmd）
rem    3. 保留原来的 watch_later 播放进度与 cache
rem    4. 校验关键文件，并检查 VapourSynth 运行时是否就绪
rem    失败自动回滚：把备份文件夹改名回 portable_config
rem ============================================================

set "SYS=%SystemRoot%\System32"
set "PS=%SYS%\WindowsPowerShell\v1.0\powershell.exe"

set "TARGET="
set "YES="
if /i "%~1"=="-y" set "YES=1"
if /i "%~2"=="-y" set "YES=1"
if not defined YES set "TARGET=%~1"
if not defined YES goto :args_done
if /i "%~1"=="-y" set "TARGET=%~2"
if not defined TARGET set "TARGET=%~1"
:args_done
if /i "%TARGET%"=="-y" set "TARGET="

echo.
echo ===== mpv 配置一键部署 =====
echo 仓库: pklwj/mpv-config   main 分支
echo.

rem --- 1. 解析目标目录 ---
if defined TARGET goto :target_check
if exist "%~dp0mpv.exe" set "TARGET=%~dp0"
if defined TARGET goto :target_check
echo 未在脚本旁边找到 mpv.exe。
echo 请把 mpv 文件夹（里面有 mpv.exe）拖进本窗口后按回车；直接回车 = 取消。
set /p "TARGET=目录: "
if not defined TARGET goto :cancelled

:target_check
set "TARGET=%TARGET:"=%"
for %%I in ("%TARGET%") do set "TARGET=%%~fI"
if "%TARGET:~-1%"=="\" if not "%TARGET:~3%"=="" set "TARGET=%TARGET:~0,-1%"
if exist "%TARGET%\mpv.exe" goto :target_ok
echo [错误] 该目录下没有 mpv.exe: %TARGET%
goto :fail

:target_ok
echo 目标目录: %TARGET%

"%SYS%\tasklist.exe" /FI "IMAGENAME eq mpv.exe" /NH 2>nul | "%SYS%\findstr.exe" /i /c:"mpv.exe" >nul
if errorlevel 1 goto :not_running
echo [错误] 检测到 mpv.exe 正在运行，请先完全退出 mpv 后再运行本脚本。
goto :fail

:not_running
if defined YES goto :go
echo.
echo 将执行:
echo   1. 把现有 portable_config 改名为 portable_config.bak-时间戳 备份
echo   2. 拷入 GitHub 上的最新配置，保留 watch_later 播放进度与 cache
if defined MPV_CONFIG_SRC echo   来源: 本地目录 %MPV_CONFIG_SRC%
if not defined MPV_CONFIG_SRC echo   来源: GitHub 下载
echo.
set /p "OK=按回车继续，输入 n 取消: "
if /i "%OK%"=="n" goto :cancelled

:go
rem --- 2. 获取配置源 ---
set "SRC="
if not defined MPV_CONFIG_SRC goto :net_src
if exist "%MPV_CONFIG_SRC%\mpv.conf" set "SRC=%MPV_CONFIG_SRC%"
if defined SRC goto :src_ok

:net_src
set "WORK=%TEMP%\mpv-deploy-%RANDOM%%RANDOM%"
mkdir "%WORK%" >nul 2>nul
set "GIT_TERMINAL_PROMPT=0"
"%SYS%\where.exe" git >nul 2>nul
if errorlevel 1 goto :use_zip
echo [1/3] 从 GitHub 克隆 pklwj/mpv-config ...
git clone --depth 1 --quiet https://github.com/pklwj/mpv-config.git "%WORK%\repo"
if not exist "%WORK%\repo\mpv.conf" goto :use_zip
set "SRC=%WORK%\repo"
goto :src_ok

:use_zip
echo [1/3] git 不可用或克隆失败，改用 zip 下载 ...
"%SYS%\curl.exe" -fsSL --retry 2 -o "%WORK%\repo.zip" https://codeload.github.com/pklwj/mpv-config/zip/refs/heads/main
if not exist "%WORK%\repo.zip" goto :src_fail
"%PS%" -NoProfile -Command "Expand-Archive -LiteralPath '%WORK%\repo.zip' -DestinationPath '%WORK%\x' -Force"
if not exist "%WORK%\x\mpv-config-main\mpv.conf" goto :src_fail
set "SRC=%WORK%\x\mpv-config-main"

:src_ok
if not exist "%SRC%\mpv.conf" goto :src_fail
if not exist "%SRC%\input.conf" goto :src_fail

rem --- 3. 备份并部署 ---
set "TS="
for /f %%i in ('%PS% -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss" 2^>nul') do set "TS=%%i"
if not defined TS set "TS=manual"
set "CFG=%TARGET%\portable_config"
set "BAK="
echo [2/3] 部署到 %CFG% ...

if not exist "%CFG%" goto :do_copy
set "BAK=%TARGET%\portable_config.bak-%TS%"
if exist "%BAK%" set "BAK=%BAK%-%RANDOM%"
move "%CFG%" "%BAK%" >nul
if not errorlevel 1 goto :backup_ok
echo [错误] 无法备份现有 portable_config，可能有文件被占用。
goto :fail
:backup_ok
echo 旧配置已备份到: %BAK%

:do_copy
"%SYS%\robocopy.exe" "%SRC%" "%CFG%" /E /XD .git linux /XF README.md deploy.cmd /NFL /NDL /NJH /NJS /NP >nul
if not errorlevel 8 goto :copy_ok
echo [错误] 拷贝配置失败，正在回滚 ...
if exist "%CFG%" rmdir /s /q "%CFG%"
if defined BAK if exist "%BAK%" move "%BAK%" "%CFG%" >nul
goto :fail

:copy_ok
if not defined BAK goto :verify
if exist "%BAK%\watch_later" "%SYS%\robocopy.exe" "%BAK%\watch_later" "%CFG%\watch_later" /E /NFL /NDL /NJH /NJS /NP >nul
if exist "%BAK%\cache" "%SYS%\robocopy.exe" "%BAK%\cache" "%CFG%\cache" /E /NFL /NDL /NJH /NJS /NP >nul
echo 已保留原有 watch_later 播放进度与 cache。

rem --- 4. 校验 ---
:verify
echo [3/3] 校验 ...
set "OKCFG=1"
if not exist "%CFG%\mpv.conf" set "OKCFG="
if not exist "%CFG%\input.conf" set "OKCFG="
if not exist "%CFG%\custom-opts.conf" set "OKCFG="
if not exist "%CFG%\shaders\Anime4K_Clamp_Highlights.glsl" set "OKCFG="
if not exist "%CFG%\vs\SVP_60.vpy" set "OKCFG="
if not exist "%CFG%\scripts\uosc\main.lua" set "OKCFG="
if not exist "%CFG%\scripts\quick_stats.lua" set "OKCFG="
set "COUNT=0"
for /f %%N in ('dir /s /b /a-d "%CFG%" 2^>nul ^| "%SYS%\find.exe" /c /v ""') do set "COUNT=%%N"
set "VER="
if exist "%SRC%\.git" for /f %%i in ('git -C "%SRC%" rev-parse --short HEAD 2^>nul') do set "VER=%%i"
set "VS=OK"
if not exist "%TARGET%\VSScript.dll" set "VS="
if not exist "%TARGET%\vs-plugins\svpflow2_vs.dll" set "VS="
if not exist "%TARGET%\Lib\site-packages\k7sfunc" set "VS="

echo.
echo ===== 部署结果 =====
if defined OKCFG goto :cfg_ok
echo [警告] 关键文件缺失，请检查: %CFG%
goto :summary
:cfg_ok
echo 配置校验通过，共 %COUNT% 个文件
if defined VER echo 配置版本: commit %VER%
if defined BAK echo 旧配置备份: %BAK%
if defined BAK echo 回滚方法: 删除 portable_config，把备份文件夹改名回 portable_config

:summary
if /i "%VS%"=="OK" goto :vs_ok
echo VapourSynth 运行时: 缺失 —— 着色器可用，但补帧会失败
echo   需把运行时放到 mpv.exe 同级，安装清单见仓库 README 的「补帧」一节
goto :done
:vs_ok
echo VapourSynth 运行时: 已就绪，补帧可用

:done
echo.
echo 部署完成。
if defined YES goto :cleanup
pause
goto :cleanup

:cancelled
echo 已取消，未改动任何文件。
if defined YES goto :cleanup
pause
goto :cleanup

:src_fail
echo [错误] 获取配置失败：网络不通或仓库不可访问。
echo   代理环境可先设置 HTTPS_PROXY 再重试，例如:
echo     set HTTPS_PROXY=http://127.0.0.1:7890
goto :fail

:fail
echo.
echo 部署未完成，原配置未受影响。
if defined YES goto :cleanup
pause

:cleanup
if not defined WORK goto :end
if not exist "%WORK%" goto :end
"%SYS%\attrib.exe" -r -h -s "%WORK%\*" /s /d >nul 2>nul
rmdir /s /q "%WORK%" >nul 2>nul
:end
endlocal
exit /b 0
