# 테이블 데모

기존 모바일 서비스의 공개 정보와 Android 앱의 제한적인 정적 분석을 참고해 유사한 사용자 흐름을 구현한 독립 Flutter 데모입니다. 특정 버전 일부만 분석했으며 원본의 서버나 전체 동작을 확인한 것은 아닙니다.

식당 정보는 가상입니다. 예약은 기기에 저장되는 시뮬레이션이며 실제 식당에 전달되지 않습니다.

## 데모 페이지

[웨이팅 데모 (Vercel)](https://table-waiting-demo.vercel.app/) · [기존 GitHub Pages 데모](https://ilb72.github.io/table-demo/)

## 웨이팅

Supabase에 연결된 공유 대기열로 원격 등록, 대기 순서 조회, 취소와 순서 미루기를 지원합니다. 식당 상세의 접수 버튼은 매장이 설정한 원격 웨이팅 상태와 실제 대기 팀 수를 보여줍니다. 매장 관리자는 만석일 때 원격 접수를 열고 좌석이 생기면 닫을 수 있습니다. 대기 팀이 0팀이어도 만석이면 첫 번째 대기자가 접수할 수 있습니다. 매장 관리자는 인증 후 현장 접수, 호출, 입장, 취소, 복구 및 접수 상태 변경을 할 수 있습니다. 매장 상태는 시범 설정으로 실제 좌석 정보가 아닙니다. 8초 주기 갱신 방식이며 푸시·문자 알림, 실제 매장 연동, 기기 간 대기표 복구는 지원하지 않습니다. 관리자로 로그인하면 현재 기기의 익명 고객 세션이 교체됩니다.

이 프로젝트는 시범용이며 남용 방지, 계정 복구, 알림, 개인정보 처리, 운영 감시 등 실제 운영에 필요한 기능을 갖추지 않았습니다. 익명 로그인과 공개 키가 사용되므로 실제 고객 데이터를 입력하지 마세요.

## 실행 및 재현

Flutter SDK 설치 후 다음 명령을 실행합니다.

```sh
flutter pub get
flutter run
flutter test
flutter build web --release --base-href /
```

별도 Supabase 프로젝트를 사용하려면 `supabase/migrations`의 SQL을 순서대로 적용하고 익명 인증을 활성화한 뒤 다음과 같이 공개용 키를 지정합니다. service_role 키는 앱에 넣지 마세요.

```sh
flutter run --dart-define=SUPABASE_URL=https://PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLIC_KEY
```

매장 관리자 계정은 Supabase Auth에서 생성하고 해당 사용자 UUID와 매장 ID를 `wait_managers`에 연결해야 합니다. 현재 기본 Supabase 프로젝트는 샘플 데이터 전용입니다. Vercel 배포는 빌드 결과를 담은 `vercel-deploy` 브랜치를 사용하므로 소스의 `main`만 변경해도 배포본이 자동 갱신되지 않습니다.

iOS 빌드 및 시뮬레이터 테스트에는 macOS와 Xcode가 필요하며 이번 변경은 iOS에서 검증하지 않았습니다.


