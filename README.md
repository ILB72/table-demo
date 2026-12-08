# 테이블 데모

Flutter 기반 식당 탐색·예약 데모. 데이터는 가상이며 실제 식당의 예약이나 결제가 발생하지 않습니다.

## 실행
Flutter SDK 설치 후 이 폴더에서 다음 명령을 실행하세요.

```sh
flutter create --platforms=android,ios .
flutter pub get
flutter run
```

iOS 실행과 빌드에는 macOS 및 Xcode가 필요합니다. 찜과 예약은 기기에 저장됩니다. 이미지는 인터넷 연결이 필요합니다.

## 범위
검색, 카테고리, 식당 상세, 날짜·시간·인원 선택, 예약 생성/취소, 찜, 마이 화면. 로그인·결제·실제 웨이팅·서버 연동은 구현하지 않았습니다. 실제 서비스와 무관한 독립 데모입니다.

## iOS 시뮬레이터 테스트
macOS에서 Xcode 및 Flutter 설치 후 프로젝트 폴더에서 실행합니다.

```sh
flutter pub get
open -a Simulator
flutter devices
flutter test integration_test/app_test.dart -d <시뮬레이터 ID>
flutter run -d <시뮬레이터 ID>
```

iOS 빌드 및 시뮬레이터 테스트는 아직 수행하지 않았습니다. 실제 iPhone 설치에는 Xcode 서명 설정이 필요합니다.
