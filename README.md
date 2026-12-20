# Znikajki

Gra pamięciowa na iPhone'a i iPada dla dzieci w wieku 4–7 lat. Dziecko zapamiętuje zestaw obrazków, jeden z nich znika, a zadaniem jest wskazać, którego brakuje. Za każdy ukończony poziom dostaje naklejkę do albumu.

<p>
  <img src="screenshots/01-home.jpg" width="200" alt="Ekran główny">
  <img src="screenshots/02-lands.jpg" width="200" alt="Wybór krainy">
  <img src="screenshots/03-memorize.jpg" width="200" alt="Zapamiętywanie obrazków">
</p>
<p>
  <img src="screenshots/04-question.jpg" width="200" alt="Który obrazek zniknął?">
  <img src="screenshots/05-reward.jpg" width="200" alt="Nagroda: nowa naklejka">
  <img src="screenshots/06-album.jpg" width="200" alt="Album z naklejkami">
</p>


https://github.com/user-attachments/assets/fee900cc-7f66-46ab-98ad-bfc6ba82d667


## Co jest w grze

- 6 krain (Leśna Polana, Kolorowe Miasto, Wyspa Dinozaurów, Morska Głębia, Owocowy Ogród, Kraina Zabawek), w każdej 7 poziomów: razem 42 poziomy, 72 ilustracje i 42 naklejki.
- Poziomy odblokowują się po kolei. Trudność rośnie: więcej obrazków i odpowiedzi do wyboru, a na wyższych poziomach obrazki zmieniają miejsca.
- Bez kar i presji. Po błędnej odpowiedzi dziecko może zobaczyć obrazki jeszcze raz.
- Album naklejek, dźwięki z przełącznikiem, reset postępu (wymaga przytrzymania przycisku przez 3 sekundy, żeby dziecko nie skasowało postępu przypadkiem).
- Język polski i angielski, iPhone (pion) i iPad (wszystkie orientacje), VoiceOver, Dynamic Type i Reduce Motion.
- Działa w pełni offline. Brak kont, reklam, zakupów, analityki i zewnętrznych bibliotek. Postęp zostaje na urządzeniu.

## Technologie i architektura

- **Swift 6 i SwiftUI**, minimalnie iOS 18.0. Tryb języka Swift 6, Approachable Concurrency, domyślna izolacja `MainActor`.
- **MVVM** dopasowane do skali aplikacji: logika gry w `GameViewModel` jako maszyna stanów, widoki bez logiki biznesowej.
- **Zapis postępu** w pliku JSON przez `ProgressStore` (actor). Plik zapisuje się w całości albo wcale, ma kopię zapasową, a gdy się uszkodzi, gra wczytuje kopię, więc dziecko nie traci naklejek.
- **Katalog treści w Swifcie** (`Domain/Catalog.swift`) ze stałymi identyfikatorami, żeby aktualizacje nie psuły zapisanego postępu.
- **Ilustracje** jako wektorowe pliki SVG w jednym stylu, generowane skryptami. Dźwięki są syntetyzowane, bez gotowych bibliotek dźwięków.
- **Własny layout** (`CenteredRowsLayout`), dzięki któremu obrazki płynnie zmieniają miejsca, gdy plansza zmienia liczbę kolumn.
- **XcodeGen**: projekt Xcode jest generowany z `project.yml`.
- **Zabezpieczenie wydania**: build do App Store zatrzymuje się, jeśli w projekcie zostały grafiki zastępcze.

```
Znikajki/
  App/            punkt startowy, nawigacja, stan aplikacji
  Domain/         modele, katalog krain, zasady postępu
  Game/           generator rund, maszyna stanów gry, plansza
  Screens/        ekrany: start, krainy, poziomy, nagroda, album, ustawienia
  DesignSystem/   kolory, typografia, przyciski
  Persistence/    zapis postępu (JSON, kopia zapasowa)
  Audio/          efekty dźwiękowe
  Resources/      ilustracje, dźwięki, ikona, tłumaczenia
ZnikajkiTests/    testy jednostkowe (Swift Testing)
ZnikajkiUITests/  testy interfejsu (XCTest)
```

## Testy

- **Testy jednostkowe (Swift Testing)**: generator rund, zasady postępu, maszyna stanów gry, zapis i odczyt postępu (również uszkodzony plik i nieudany zapis), katalog treści.
- **Testy UI (XCTest)**: nawigacja, cofanie gestem, pełne przejście poziomu, pauza, reset postępu, dokumenty.
- Testy działają na tymczasowych katalogach i nie dotykają prawdziwych danych.
- Sprawdzane na iOS 26 (iPhone 17) i iOS 18 (iPhone 16), a także ręcznie na iPhonie SE, iPadach i prawdziwym urządzeniu przez TestFlight.

Przykład błędu złapanego podczas testów na telefonie: po ponownym uruchomieniu znikał postęp. Przyczyną było `URL.path()`, które koduje spację w nazwie katalogu `Application Support`, więc aplikacja nie widziała zapisanego pliku. Testy jednostkowe tego nie wykryły, bo używały ścieżek bez spacji. Poprawka objęła też nowe testy, które przed nią nie przechodziły.

## Jak uruchomić

Wymagania: Xcode 26 i [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate
open Znikajki.xcodeproj
```

Testy z terminala:

```bash
xcodebuild -project Znikajki.xcodeproj -scheme Znikajki \
  -destination 'platform=iOS Simulator,name=iPhone 17' test
```

## Jak powstawała aplikacja

Aplikację zbudowałam we współpracy z asystentem AI **Claude Code** (Anthropic). Ja odpowiadałam za pomysł, decyzje produktowe, akceptację każdego etapu i testy na urządzeniu. Claude pisał kod, testy, ilustracje i dokumentację według moich decyzji.

Pracowałam według stałego procesu, opisanego w **skillach**, czyli zestawach instrukcji dla Claude, każdy na inny etap:

1. **ios-spec**: specyfikacja produktu (zakres MVP, funkcje, kryteria akceptacji).
2. **ios-design**: projekt UX/UI, makiety, styl ilustracji, ikona i system wizualny.
3. **ios-scaffold**: szkielet techniczny (projekt XcodeGen, modele, zapis danych, nawigacja, fundamenty testów).
4. **ios-feature**: implementacja funkcji w małych krokach, każda z testami.
5. **ios-qa**: kontrola jakości, testy regresji i przegląd na różnych urządzeniach.
6. **ios-standards**: wspólne zasady techniczne dla Swifta i iOS (współbieżność, architektura, testy).
7. **ios-appstore**: przygotowanie do App Store (opisy, zrzuty ekranu, odpowiedzi o prywatności, dokumenty prawne).

Do niezależnego przeglądu kodu służył jeden **subagent**, **qa-reviewer**. Ma tylko prawo do odczytu: sprawdza kod, wymagania i wyniki testów, a następnie zwraca listę uwag. Niczego sam nie zmienia, więc każda poprawka przechodziła przez główną sesję i moją akceptację.

Każdy etap kończył się moją decyzją. Specyfikację i projekt zatwierdzałam przed rozpoczęciem kodowania, a ilustracje każdej krainy osobno. Błędy znalezione na telefonie, np. znikający postęp czy prześwitujące animacje pod zasłoną planszy, zgłaszałam z nagraniami, a poprawki sprawdzałam ponownie.

## Uwagi do tej kopii

- Angielska nazwa aplikacji: **What's Gone?**.
- To repozytorium jest kopią projektu przygotowaną na potrzeby portfolio.
- Dokumenty projektowe, notatki z pracy i pełne dokumenty prawne nie są częścią tego repozytorium. W aplikacji zastępują je przykładowe teksty.
- Projekt nie ma skonfigurowanego podpisywania, więc uruchamia się w symulatorze.

## Prawa

© 2026 Ewelina Danowska. Wszelkie prawa zastrzeżone.
