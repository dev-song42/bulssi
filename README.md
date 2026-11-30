# 불씨

**에이전트에게 일을 맡기고 자리를 비울 때, 불씨를 피워 보세요!**

불씨는 컴퓨터의 자동 절전을 막아 주는 작은 모닥불입니다. Mac에서는 메뉴 막대, Windows에서는 시계 옆 알림 영역의 장작을 클릭하세요. 노트북 덮개를 열어 둔 채 화면을 잠그면, 화면이 꺼져도 로컬 에이전트가 작업을 이어갈 수 있습니다. 빌드나 다운로드를 켜 두고 자리를 비울 때도 쓸 수 있어요.

## 다운로드

- **[Mac 다운로드 (.zip)](https://github.com/dev-song42/bulssi/releases/latest/download/Bulssi.zip)**<br>
  Apple Silicon(M 시리즈) · macOS 13 이상 · [릴리스 노트](https://github.com/dev-song42/bulssi/releases/latest)
- **[Windows 다운로드 (.zip)](https://github.com/dev-song42/bulssi/releases/download/v0.2.1-windows-beta.1/Bulssi-windows-x64.zip)**<br>
  Windows 11 x64 (Intel·AMD) · [릴리스 노트](https://github.com/dev-song42/bulssi/releases/tag/v0.2.1-windows-beta.1)

## 설치와 첫 실행

**Mac**

1. `Bulssi.zip`을 받아 압축을 푸세요.
2. **불씨.app**을 **응용 프로그램** 폴더로 옮긴 뒤 더블클릭하세요.
3. 화면 상단 메뉴 막대에 장작 두 토막이 나타나면 준비된 거예요.

<details>
<summary>Mac에서 처음 열 때 개발자를 확인할 수 없다고 나오나요?</summary>

현재 Mac 배포본은 Apple 공증을 받지 않았습니다. 이 저장소의 릴리스에서 받은 앱인지 확인한 뒤, **시스템 설정 → 개인정보 보호 및 보안 → 그래도 열기**에서 불씨의 실행을 승인하세요. [Apple의 첫 실행 안내](https://support.apple.com/ko-kr/102445)

</details>

**Windows**

1. `Bulssi-windows-x64.zip`을 받아 **모두 압축 풀기**를 선택하세요.
2. 폴더 안의 **Bulssi.exe**를 더블클릭하세요. 처음에는 꺼진 상태로 시작합니다.
3. 작업 표시줄 시계 옆에서 장작 아이콘을 찾으세요. 보이지 않으면 **숨겨진 아이콘 표시(⌃)**를 열어 보세요.

Windows 배포본은 코드 서명되지 않았습니다. GitHub Actions의 Windows 환경에서 배포 ZIP의 앱이 시작되는 것까지 확인했습니다. 실제 Windows 노트북의 화면 잠금·절전 동작은 아직 검증하지 않았습니다.

## 사용법

- **켤 때** — 장작을 한 번 클릭하세요. 불꽃이 일렁이는 동안 자동 절전을 막아 줍니다.
- **끌 때** — 모닥불을 다시 클릭하세요. 두 플랫폼 모두 우클릭 메뉴 맨 위의 상태 항목으로도 켜고 끌 수 있어요.
- **시간을 정해 둘 때** — 우클릭 → **타이머 설정…**에서 시간과 분을 입력하고 **시작**을 누르세요. 시간이 다 되면 자동으로 꺼지고, 도중에 직접 끄면 타이머도 취소됩니다.

남은 시간은 **Mac에서는 모닥불 아래**, **Windows에서는 아이콘 위에 마우스를 올리거나 우클릭**하면 보여요. `01:30`은 1시간 30분을 뜻하고, 마지막 1분은 `00:01`로 표시됩니다. 종료 시각은 두 플랫폼 모두 우클릭 메뉴에서 확인할 수 있어요.

**Mac 메뉴 막대**

![Mac 메뉴 막대 예시. 왼쪽은 우클릭 메뉴의 켜짐 항목, 오른쪽은 모닥불 아래에 표시된 남은 시간 01:30](docs/images/menu-timer.gif)

**Windows 알림 영역** · 시계 옆 모닥불에 마우스를 올렸을 때의 예시입니다.

![Windows 작업 표시줄 예시. 시계 옆 모닥불에 마우스를 올리면 ‘불씨 · 켜짐 · 01:30 남음’이 표시됩니다.](docs/images/windows-tray.png)
