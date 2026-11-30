@echo off
setlocal EnableDelayedExpansion

:: ----------------------------------------------------------------------
:: ROUTE RIOT - YOLO26n + BYTETRACK PASSENGER VISION TEST RUNNER
:: ----------------------------------------------------------------------

:: Ensure we are ALWAYS executing from the route-riot project root directory
if exist "computer_vision" (
    rem Already in route-riot root
) else if exist "..\computer_vision" (
    cd ..
) else if exist "route-riot\computer_vision" (
    cd route-riot
) else (
    cd /d "%~dp0"
    if exist "..\computer_vision" cd ..
    if exist "route-riot\computer_vision" cd route-riot
)

:: Locate Python executable
set "PYTHON_CMD=python"
where python >nul 2>nul
if %ERRORLEVEL% neq 0 (
    where py >nul 2>nul
    if !ERRORLEVEL! equ 0 (
        set "PYTHON_CMD=py"
    ) else (
        echo [ERROR] Python was not found in system PATH.
        echo Please ensure Python 3.10+ is installed and accessible.
        pause
        exit /b 1
    )
)

echo ======================================================================
echo   ROUTE RIOT - YOLO26n + BYTETRACK COMPUTER VISION TESTER
echo ======================================================================
echo Working Directory : %CD%
echo Python Runtime    : %PYTHON_CMD%
echo ======================================================================
echo.
echo Select Test Mode:
echo   [1] Synthetic Verification [YOLO26n + ByteTrack + FastAPI Ingest]
echo   [2] Laptop Inbuilt Webcam [Integrated Hardware Camera]
echo   [3] DroidCam Video [Phone Camera over USB/Wi-Fi Option]
echo   [4] Android IP Webcam Stream [Enter http://...:8080/video URL]
echo   [5] Full Edge Pipeline [computer_vision\main.py]
echo   [6] Pre-Flight Environment Diagnostic Check
echo.
set "mode=1"
set /p mode="Enter choice [1-6] (default 1): "

:: Strip potential surrounding quotes or spaces
set "mode=%mode:"=%"
set "mode=%mode: =%"
if "%mode%"=="" set "mode=1"

if "%mode%"=="1" goto run_verify
if "%mode%"=="2" goto run_webcam
if "%mode%"=="3" goto run_droidcam
if "%mode%"=="4" goto run_ipcam
if "%mode%"=="5" goto run_pipeline
if "%mode%"=="6" goto run_diag
goto run_verify

:run_verify
echo.
echo Running YOLO26n Synthetic Verification...
%PYTHON_CMD% scripts\test_yolo_live.py --verify
goto done

:run_webcam
echo.
echo Launching Laptop Inbuilt Webcam Stream with YOLO26n...
echo Note: If video is black or shows a camera-off icon, ensure your laptop's
echo       physical privacy slider above the screen is slid open.
%PYTHON_CMD% scripts\test_yolo_live.py --webcam
goto done

:run_droidcam
echo.
echo Launching DroidCam Video Stream with YOLO26n (Index 1)...
echo Note: Ensure DroidCam app is started on your phone and connected via USB/Wi-Fi.
%PYTHON_CMD% scripts\test_yolo_live.py --droidcam
goto done

:run_ipcam
echo.
set "camurl="
set /p camurl="Enter IP Webcam URL [default: http://192.168.1.150:8080/video]: "
set "camurl=!camurl:"=!"
set "camurl=!camurl: =!"
if "!camurl!"=="" set "camurl=http://192.168.1.150:8080/video"
echo Connecting YOLO26n to !camurl!...
%PYTHON_CMD% scripts\test_yolo_live.py --camera "!camurl!"
goto done

:run_pipeline
echo.
echo ======================================================================
echo   [5] FULL EDGE PASSENGER TRACKING PIPELINE (computer_vision\main.py)
echo ======================================================================
echo Select Camera Source for Edge Pipeline:
echo   [1] Laptop Inbuilt Webcam (default)
echo   [2] DroidCam (Phone via USB/Wi-Fi)
echo   [3] IP Phone Webcam (http://... URL)
echo.
set "edgecam=1"
set /p edgecam="Enter choice [1-3] (default 1): "
set "camparam=inbuilt"
if "%edgecam%"=="2" set "camparam=droidcam"
if "%edgecam%"=="3" (
    set "ipurl="
    set /p ipurl="Enter IP stream URL [default http://192.168.1.150:8080/video]: "
    if "!ipurl!"=="" set "ipurl=http://192.168.1.150:8080/video"
    set "camparam=!ipurl!"
)
echo.
echo Running Full Edge Pipeline on source: !camparam!...
%PYTHON_CMD% computer_vision\main.py --camera-url !camparam!
if %ERRORLEVEL% neq 0 (
    echo.
    echo [ERROR] Pipeline stopped with exit code %ERRORLEVEL%.
)
goto done

:run_diag
echo.
echo Running Pre-Flight Environment Diagnostic Check...
%PYTHON_CMD% computer_vision\main.py --check-env
goto done

:done
echo.
echo ======================================================================
echo Test execution complete.
pause
