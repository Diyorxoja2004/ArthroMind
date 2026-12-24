// ArthroMind — lib/main.dart
// Research/demo only. AI results and research classifications require clinician review.
// IMPORTANT: A Flutter .env file is NOT a safe place for production API secrets.
// Route OpenAI requests through your authenticated backend before deployment.
// Data is stored in plaintext within the app sandbox: NOT production-ready PHI storage.
// Confirm the proposed 18-joint template with the research supervisor.
// AI scores and percentages are tentative and are NOT validated radiological scores.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint, debugPrintStack;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: '.env');
  } catch (error) {
    // Missing .env disables AI requests, but must not prevent app startup.
    debugPrint('ArthroMind: .env could not be loaded: $error');
  }

  final state = ArthroMindState();

  // Render Flutter first. File-system initialization must never leave the
  // application stuck on a blank screen if a plugin or saved file fails.
  runApp(ArthroMindApp(state: state));
  await state.initializeStorage();
}

const Color kInk = Color(0xFF23354D);
const Color kMuted = Color(0xFF718092);
const Color kBackground = Color(0xFFF6F7F9);
const Color kRed = Color(0xFFB43B47);
const Color kGreen = Color(0xFF2E7D5B);
const Color kAmber = Color(0xFFC98917);

class ArthroMindApp extends StatelessWidget {
  final ArthroMindState state;
  const ArthroMindApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'ArthroMind',
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: kBackground,
          colorScheme: ColorScheme.fromSeed(seedColor: kInk),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            foregroundColor: kInk,
            centerTitle: true,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE1E5EA)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE1E5EA)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: kInk, width: 1.4),
            ),
          ),
        ),
        home: const ArthroMindStartupGate(),
      ),
    );
  }
}

/// Keep saved patient records protected: do not silently overwrite the JSON
/// with demo patients when reading it fails. A retry shows the exact error.
class ArthroMindStartupGate extends StatelessWidget {
  const ArthroMindStartupGate({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ArthroMindState>();

    if (state.storageInitializing) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 18),
              Text('ArthroMind: ma’lumotlar yuklanmoqda...'),
            ],
          ),
        ),
      );
    }

    final startupError = state.storageInitializationError;
    if (startupError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('ArthroMind — ishga tushirish')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 52, color: kRed),
                  const SizedBox(height: 16),
                  const Text(
                    'Ilovaning saqlash tizimini ochib bo‘lmadi',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  SelectableText(
                    startupError,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  if (kIsWeb == false)
                    FilledButton.icon(
                      onPressed: state.initializeStorage,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Qayta urinish'),
                    ),
                  const SizedBox(height: 14),
                  const Text(
                    'Saqlangan bemorlar o‘chirilmadi. Xatolik matnini '
                    'nusxalab yuboring. Ilova ma’lumotlarini tozalamang.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return const WelcomePage();
  }
}

enum AppLanguage { uz, ru, en }

extension AppLanguageX on AppLanguage {
  String get code => name;
  String get label {
    switch (this) {
      case AppLanguage.uz:
        return 'O‘zbekcha';
      case AppLanguage.ru:
        return 'Русский';
      case AppLanguage.en:
        return 'English';
    }
  }

  String get instructionName {
    switch (this) {
      case AppLanguage.uz:
        return 'Uzbek';
      case AppLanguage.ru:
        return 'Russian';
      case AppLanguage.en:
        return 'English';
    }
  }
}

class T {
  static const Map<String, Map<String, String>> data = {
    'uz': {
      'home': 'Bosh sahifa', 'patients': 'Bemorlar', 'analysis': 'Tahlillar',
      'profile': 'Profil', 'hello': 'Salom, Doktor',
      'today': 'Bemorlarning tadqiqot ko‘rsatkichlari',
      'add': 'Yangi bemor qo‘shish', 'save': 'Saqlash', 'saved': 'Bemor saqlandi',
      'search': 'Bemorni qidirish...', 'fullName': 'F.I.Sh.',
      'birth': 'Tug‘ilgan sana', 'gender': 'Jinsi', 'male': 'Erkak',
      'female': 'Ayol', 'phone': 'Telefon', 'clinical': 'Klinik ma’lumotlar',
      'duration': 'Kasallik davomiyligi', 'years': 'yil', 'months': 'oy',
      'positive': 'Musbat', 'negative': 'Manfiy', 'erosions': 'Rentgen eroziyalari',
      'yes': 'Bor', 'no': 'Yo‘q', 'xray': 'Rentgenografiya', 'uzi': 'UZI',
      'mri': 'MRI', 'visualization': 'Vizualizatsiya',
      'chooseImage': 'Rentgen tasvirini tanlash',
      'analyzeXray': 'Rentgenni AI bilan tahlil qilish',
      'reanalyzeXray': 'Qayta tahlil qilish',
      'analyzing': 'Rentgen tahlil qilinmoqda...',
      'selectImage': 'Avval rentgen tasvirini tanlang.',
      'xrayResult': 'AI rentgen xulosasi',
      'steinbrocker': 'Steinbrocker bosqichi',
      'cannotAssess': 'Aniqlab bo‘lmadi',
      'larsen': 'Larsen indeksi (18 bo‘g‘im)',
      'larsenManual': 'Shifokor baholashi: har bir bo‘g‘im 0–5 ball',
      'larsenIncomplete': '18 ta bo‘g‘imning hammasi baholanmagan',
      'larsenSuggestion': 'AI taxminlari (tasdiqlanmagan)',
      'joint': 'Bo‘g‘im', 'unrated': 'Baholanmagan',
      'unified': 'ANXA1 + DAS28 + Rentgenografiya',
      'anxStatus': 'ANXA1 tadqiqot oralig‘i',
      'inRange': '880–8000 pg/mL oralig‘ida',
      'belowRange': '880 pg/mL dan past',
      'aboveRange': '8000 pg/mL dan yuqori',
      'remission': 'Remissiya', 'low': 'Past faollik',
      'medium': 'O‘rtacha faollik', 'high': 'Yuqori faollik',
      'risk': 'Kasallik faolligi (DAS28)',
      'review': 'Mutaxassis tasdig‘i zarur',
      'noClassification': 'Uch mezon bir toifaga mos kelmadi yoki Larsen to‘liq emas. Shifokor baholashi kerak.',
      'remodeling': 'Remodellanish tadqiqot toifasi',
      'protocolTitle': 'Tadqiqot protokoli — davolash haqida ma’lumot',
      'protocolLow': 'Hujjat: bazis terapiya (metotreksat yoki leflunomid).',
      'protocolMedium': 'Hujjat: bazis terapiya bilan JAK ingibitori yoki biologik preparat.',
      'protocolHigh': 'Hujjat: bazis terapiya bilan JAK ingibitori va biologik preparat.',
      'doctorOnly': 'Bu dissertatsiya qoidasi, tasdiqlangan retsept algoritmi emas. Davoni faqat revmatolog tanlaydi.',
      'disclaimer': 'TADQIQOT PROTOTIPI: AI natijasi rentgenolog xulosasi, tashxis yoki shifokor qarorini almashtirmaydi.',
      'aiAssistant': 'AI yordamchi', 'askAi': 'AI ga savol yozing...',
      'quickAnalyze': 'Ko‘rsatkichlarni tushuntirish',
      'quickRisk': 'Faollik va remodellanishni tushuntirish',
      'quickTreatment': 'Protokolni tushuntirish',
      'aiEmpty': 'Tanlangan bemor haqida savol bering.',
      'aiContext': 'Faqat klinik ko‘rsatkichlar yuboriladi; ism va telefon yuborilmaydi.',
      'clearChat': 'Suhbatni tozalash', 'aiButton': 'AI xulosasi',
      'patientProfile': 'Bemor profili', 'history': 'Ko‘rsatkichlar tarixi',
      'date': 'Sana', 'dynamics': 'Dinamika',
      'language': 'Til', 'about': 'ArthroMind haqida',
      'doctor': 'Doktor', 'welcomeSub': 'Revmatoid artritda remodellanishni tadqiqot uchun baholash',
      'login': 'Demo ilovaga kirish', 'register': 'Demo rejimi',
      'required': 'Majburiy maydon', 'number': 'To‘g‘ri musbat son kiriting',
      'badDate': 'Tug‘ilgan sana noto‘g‘ri', 'badDuration': 'Oy 0–11 oralig‘ida bo‘lishi kerak',
      'apiMissing': 'OPENAI_API_KEY .env faylida topilmadi.',
      'aiError': 'AI so‘rovida xatolik yuz berdi.',
      'imageTooBig': 'Rasm juda katta (8 MB dan oshmasin).',
      'notSaved': 'Saqlangan bemorlar ilova qayta ishga tushirilganda ham qoladi.',
      'reviewedScores': 'Larsen ballarini faqat mutaxassis tekshirib kiritsin.',
      'rightXray': 'O‘ng qo‘l rentgeni (R)',
      'leftXray': 'Chap qo‘l rentgeni (L)',
      'bothXraysRequired': 'Ikkala qo‘l (R va L) rentgenlarini ham tanlang.',
      'bilateralInfo': 'To‘liq 18 bo‘g‘im bahosi uchun o‘ng va chap qo‘l rentgeni alohida kerak.',
      'legacyUnassigned': 'Oldingi rentgen: qaysi qo‘l ekani noma’lum. R yoki L sifatida qayta yuklang.',
      'aiLarsenTotal': 'AI taxminiy Larsen jami',
      'aiLarsenIncomplete': 'AI barcha 18 bo‘g‘imni baholay olmadi; jami hisoblanmaydi.',
      'reviewedLarsenTotal': 'Mutaxassis kiritgan Larsen jami',
      'scoresReset': 'Rentgen o‘zgarsa, oldingi AI xulosasi va Larsen ballari yangidan baholanadi.',
      'xrayRequired': 'Bemorni saqlashdan oldin rentgen suratini tanlang.',
      'xraySaved': 'Rentgen bemorga biriktirildi va qurilmaga saqlandi.',
      'saving': 'Saqlanmoqda...',
      'saveFailed': 'Saqlashda xatolik yuz berdi.',
      'aiJointFindings': 'AI: 18 ta bo‘g‘im bo‘yicha alohida kuzatuvlar',
      'aiNoJointFindings': 'Har bir bo‘g‘imning AI bahosi rentgen tahlilidan keyin chiqadi.',
      'jointMappingNotice': '18 ta bo‘g‘im uchun vaqtinchalik xarita: har qo‘lda bilak, MCP II–V va PIP II–V. Bu tanlovni tadqiqot rahbari tasdiqlashi kerak.',
      'notVisible': 'Rentgenda baholab bo‘lmaydi',
      'aiProvisional': 'AI bahosi tasdiqlanmagan, shifokor tekshirishi kerak.',
      'storageLocal': 'Ma’lumotlar va suratlar ushbu qurilmaning ilova xotirasiga saqlanadi (prototip).',
    },
    'ru': {
      'home': 'Главная', 'patients': 'Пациенты', 'analysis': 'Анализ',
      'profile': 'Профиль', 'hello': 'Здравствуйте, доктор',
      'today': 'Исследовательские показатели пациентов',
      'add': 'Добавить пациента', 'save': 'Сохранить', 'saved': 'Пациент сохранён',
      'search': 'Поиск пациента...', 'fullName': 'Ф.И.О.', 'birth': 'Дата рождения',
      'gender': 'Пол', 'male': 'Мужчина', 'female': 'Женщина', 'phone': 'Телефон',
      'clinical': 'Клинические данные', 'duration': 'Длительность болезни',
      'years': 'лет', 'months': 'мес.', 'positive': 'Положительный',
      'negative': 'Отрицательный', 'erosions': 'Эрозии на рентгене',
      'yes': 'Да', 'no': 'Нет', 'xray': 'Рентгенография', 'uzi': 'УЗИ',
      'mri': 'МРТ', 'visualization': 'Визуализация',
      'chooseImage': 'Выбрать рентген', 'analyzeXray': 'AI-анализ рентгена',
      'reanalyzeXray': 'Повторить анализ', 'analyzing': 'Анализ рентгена...',
      'selectImage': 'Сначала выберите рентген.', 'xrayResult': 'Заключение AI',
      'steinbrocker': 'Стадия по Steinbrocker',
      'cannotAssess': 'Невозможно определить',
      'larsen': 'Индекс Larsen (18 суставов)',
      'larsenManual': 'Оценка врача: 0–5 баллов для каждого сустава',
      'larsenIncomplete': 'Не все 18 суставов оценены',
      'larsenSuggestion': 'Предположения AI (не подтверждены)',
      'joint': 'Сустав', 'unrated': 'Не оценён',
      'unified': 'ANXA1 + DAS28 + Рентгенография',
      'anxStatus': 'Диапазон ANXA1 для исследования',
      'inRange': 'В диапазоне 880–8000 pg/mL',
      'belowRange': 'Ниже 880 pg/mL', 'aboveRange': 'Выше 8000 pg/mL',
      'remission': 'Ремиссия', 'low': 'Низкая активность',
      'medium': 'Умеренная активность', 'high': 'Высокая активность',
      'risk': 'Активность заболевания (DAS28)', 'review': 'Требуется проверка специалиста',
      'noClassification': 'Три критерия не совпадают или индекс Larsen не заполнен. Необходима оценка врача.',
      'remodeling': 'Исследовательская категория ремоделирования',
      'protocolTitle': 'Исследовательский протокол — сведения о терапии',
      'protocolLow': 'Документ: базисная терапия (метотрексат или лефлуномид).',
      'protocolMedium': 'Документ: базисная терапия с ингибитором JAK или биопрепаратом.',
      'protocolHigh': 'Документ: базисная терапия с ингибитором JAK и биопрепаратом.',
      'doctorOnly': 'Правило диссертации не является утверждённым алгоритмом назначения. Лечение выбирает ревматолог.',
      'disclaimer': 'ИССЛЕДОВАТЕЛЬСКИЙ ПРОТОТИП: AI не заменяет заключение рентгенолога, диагноз или решение врача.',
      'aiAssistant': 'AI ассистент', 'askAi': 'Задайте вопрос AI...',
      'quickAnalyze': 'Объяснить показатели', 'quickRisk': 'Объяснить активность и ремоделирование',
      'quickTreatment': 'Объяснить протокол', 'aiEmpty': 'Задайте вопрос о пациенте.',
      'aiContext': 'Отправляются только клинические показатели; ФИО и телефон не отправляются.',
      'clearChat': 'Очистить чат', 'aiButton': 'Заключение AI',
      'patientProfile': 'Профиль пациента', 'history': 'История показателей',
      'date': 'Дата', 'dynamics': 'Динамика', 'language': 'Язык',
      'about': 'Об ArthroMind', 'doctor': 'Доктор',
      'welcomeSub': 'Исследовательская оценка ремоделирования при ревматоидном артрите',
      'login': 'Войти в демо', 'register': 'Демо-режим',
      'required': 'Обязательное поле', 'number': 'Введите корректное неотрицательное число',
      'badDate': 'Неправильная дата рождения', 'badDuration': 'Месяцы должны быть от 0 до 11',
      'apiMissing': 'OPENAI_API_KEY не найден в .env.',
      'aiError': 'Ошибка запроса к AI.', 'imageTooBig': 'Изображение слишком большое (макс. 8 МБ).',
      'notSaved': 'Сохранённые пациенты остаются при перезапуске приложения.',
      'reviewedScores': 'Баллы Larsen должен ввести проверяющий специалист.',
      'rightXray': 'Рентген правой кисти (R)',
      'leftXray': 'Рентген левой кисти (L)',
      'bothXraysRequired': 'Выберите снимки обеих кистей: R и L.',
      'bilateralInfo': 'Для анализа 18 суставов нужны отдельные снимки правой и левой кисти.',
      'legacyUnassigned': 'Старый снимок: сторона неизвестна. Загрузите его снова как R или L.',
      'aiLarsenTotal': 'Предварительная сумма Larsen от AI',
      'aiLarsenIncomplete': 'AI не смог оценить все 18 суставов; сумма не рассчитана.',
      'reviewedLarsenTotal': 'Сумма Larsen, введённая специалистом',
      'scoresReset': 'При изменении снимка прежний AI-анализ и оценки Larsen сбрасываются.',
      'xrayRequired': 'Перед сохранением пациента выберите рентгеновский снимок.',
      'xraySaved': 'Рентген привязан к пациенту и сохранён на устройстве.',
      'saving': 'Сохранение...',
      'saveFailed': 'Не удалось сохранить данные.',
      'aiJointFindings': 'AI: наблюдения по 18 отдельным суставам',
      'aiNoJointFindings': 'Оценка каждого сустава появится после AI-анализа рентгена.',
      'jointMappingNotice': 'Временная схема 18 суставов: запястье, MCP II–V и PIP II–V на каждой руке. Схема требует утверждения руководителем исследования.',
      'notVisible': 'Невозможно оценить на снимке',
      'aiProvisional': 'Оценка AI предварительная, необходима проверка врача.',
      'storageLocal': 'Данные и изображения сохраняются локально в приложении (прототип).',
    },
    'en': {
      'home': 'Home', 'patients': 'Patients', 'analysis': 'Analysis',
      'profile': 'Profile', 'hello': 'Hello, Doctor',
      'today': 'Research indicators for your patients',
      'add': 'Add patient', 'save': 'Save', 'saved': 'Patient saved',
      'search': 'Search patient...', 'fullName': 'Full name',
      'birth': 'Date of birth', 'gender': 'Gender', 'male': 'Male',
      'female': 'Female', 'phone': 'Phone', 'clinical': 'Clinical data',
      'duration': 'Disease duration', 'years': 'years', 'months': 'months',
      'positive': 'Positive', 'negative': 'Negative', 'erosions': 'X-ray erosions',
      'yes': 'Yes', 'no': 'No', 'xray': 'Radiography', 'uzi': 'Ultrasound',
      'mri': 'MRI', 'visualization': 'Visualization',
      'chooseImage': 'Choose X-ray', 'analyzeXray': 'Analyze X-ray with AI',
      'reanalyzeXray': 'Analyze again', 'analyzing': 'Analyzing X-ray...',
      'selectImage': 'Select an X-ray first.', 'xrayResult': 'AI X-ray report',
      'steinbrocker': 'Steinbrocker stage', 'cannotAssess': 'Cannot determine',
      'larsen': 'Larsen index (18 joints)',
      'larsenManual': 'Clinician grading: 0–5 per joint',
      'larsenIncomplete': 'Not all 18 joints have been graded',
      'larsenSuggestion': 'AI suggestions (unverified)',
      'joint': 'Joint', 'unrated': 'Not rated',
      'unified': 'ANXA1 + DAS28 + Radiography',
      'anxStatus': 'Study ANXA1 reference interval',
      'inRange': 'Within 880–8000 pg/mL',
      'belowRange': 'Below 880 pg/mL', 'aboveRange': 'Above 8000 pg/mL',
      'remission': 'Remission', 'low': 'Low activity',
      'medium': 'Moderate activity', 'high': 'High activity',
      'risk': 'Disease activity (DAS28)', 'review': 'Specialist review required',
      'noClassification': 'The three criteria are discordant or Larsen is incomplete. A clinician must review.',
      'remodeling': 'Research remodeling category',
      'protocolTitle': 'Research protocol — treatment information',
      'protocolLow': 'Document: conventional DMARD treatment (methotrexate or leflunomide).',
      'protocolMedium': 'Document: conventional DMARD with JAK inhibitor or biologic.',
      'protocolHigh': 'Document: conventional DMARD with JAK inhibitor and biologic.',
      'doctorOnly': 'This dissertation rule is not a validated prescribing algorithm. A rheumatologist decides treatment.',
      'disclaimer': 'RESEARCH PROTOTYPE: AI cannot replace a radiology report, diagnosis, or physician judgment.',
      'aiAssistant': 'AI assistant', 'askAi': 'Ask AI a question...',
      'quickAnalyze': 'Explain indicators', 'quickRisk': 'Explain activity and remodeling',
      'quickTreatment': 'Explain research protocol',
      'aiEmpty': 'Ask about the selected patient.',
      'aiContext': 'Only clinical values are sent; name and phone are not sent.',
      'clearChat': 'Clear chat', 'aiButton': 'AI summary',
      'patientProfile': 'Patient profile', 'history': 'Indicator history',
      'date': 'Date', 'dynamics': 'Dynamics', 'language': 'Language',
      'about': 'About ArthroMind', 'doctor': 'Doctor',
      'welcomeSub': 'Research assessment of joint remodeling in rheumatoid arthritis',
      'login': 'Enter demo', 'register': 'Demo mode',
      'required': 'Required field', 'number': 'Enter a valid non-negative number',
      'badDate': 'Invalid birth date', 'badDuration': 'Months must be between 0 and 11',
      'apiMissing': 'OPENAI_API_KEY not found in .env.',
      'aiError': 'AI request failed.', 'imageTooBig': 'Image is too large (max 8 MB).',
      'notSaved': 'Saved patients remain after the app restarts.',
      'reviewedScores': 'Larsen grades must be entered by a reviewing clinician.',
      'rightXray': 'Right hand X-ray (R)',
      'leftXray': 'Left hand X-ray (L)',
      'bothXraysRequired': 'Select both right (R) and left (L) hand X-rays.',
      'bilateralInfo': 'Separate right and left hand X-rays are needed for all 18 joint slots.',
      'legacyUnassigned': 'Legacy X-ray: side is unknown. Upload again as R or L.',
      'aiLarsenTotal': 'AI tentative Larsen total',
      'aiLarsenIncomplete': 'AI could not assess all 18 joints; no total is calculated.',
      'reviewedLarsenTotal': 'Clinician-entered Larsen total',
      'scoresReset': 'Changing an X-ray clears the previous AI results and Larsen grades.',
      'xrayRequired': 'Select the X-ray before saving the patient.',
      'xraySaved': 'X-ray linked to the patient and saved on this device.',
      'saving': 'Saving...',
      'saveFailed': 'Could not save the patient.',
      'aiJointFindings': 'AI: observations for each of the 18 joints',
      'aiNoJointFindings': 'Per-joint AI findings will appear after X-ray analysis.',
      'jointMappingNotice': 'Provisional 18-joint map: wrist, MCP II–V and PIP II–V on each hand. The study supervisor must approve this map.',
      'notVisible': 'Not assessable in this image',
      'aiProvisional': 'AI scores are unverified and require specialist review.',
      'storageLocal': 'Patient information and images are stored locally in this app (prototype).',
    },
  };

  static String of(AppLanguage language, String key) {
    return data[language.code]?[key] ?? data['uz']?[key] ?? key;
  }
}

enum ActivityLevel { remission, low, medium, high }

extension ActivityLevelX on ActivityLevel {
  String get key => name;
  Color get color {
    switch (this) {
      case ActivityLevel.remission:
      case ActivityLevel.low:
        return kGreen;
      case ActivityLevel.medium:
        return kAmber;
      case ActivityLevel.high:
        return kRed;
    }
  }
}


// Provisional research mapping. The provided dissertation specifies 18 hand
// joints but does not name them. Confirm these slots with the investigator.
const List<String> kResearchJoints = [
  'Right wrist',
  'Right MCP II', 'Right MCP III', 'Right MCP IV', 'Right MCP V',
  'Right PIP II', 'Right PIP III', 'Right PIP IV', 'Right PIP V',
  'Left wrist',
  'Left MCP II', 'Left MCP III', 'Left MCP IV', 'Left MCP V',
  'Left PIP II', 'Left PIP III', 'Left PIP IV', 'Left PIP V',
];

class AiJointFinding {
  final int index; // 0..17, mapped to kResearchJoints
  final int? score; // null means the joint was not assessable
  final String observation;

  const AiJointFinding({
    required this.index,
    required this.score,
    required this.observation,
  });

  Map<String, dynamic> toJson() => {
    'index': index,
    'score': score,
    'observation': observation,
  };

  static AiJointFinding? parse(dynamic raw) {
    if (raw is! Map) return null;
    final idx = raw['index'];
    if (idx is! int || idx < 1 || idx > 18) return null;
    final rawScore = raw['score'];
    final isMapped = raw['joint'] == kResearchJoints[idx - 1];
    final isAssessable = raw['assessable'] == true;
    final score = isMapped && isAssessable && rawScore is int &&
            rawScore >= 0 && rawScore <= 5
        ? rawScore : null;
    final note = raw['observation'];
    return AiJointFinding(
      index: idx - 1,
      score: score,
      observation: note is String
          ? (note.length > 500 ? note.substring(0, 500) : note)
          : '',
    );
  }

  factory AiJointFinding.fromJson(Map<String, dynamic> map) {
    final index = map['index'];
    final rawScore = map['score'];
    if (index is! int || index < 0 || index >= 18) {
      throw const FormatException('Invalid joint index');
    }
    return AiJointFinding(
      index: index,
      score: rawScore is int && rawScore >= 0 && rawScore <= 5
          ? rawScore : null,
      observation: (map['observation'] ?? '').toString(),
    );
  }
}

class ArthroMindStorage {
  static Future<Directory> get baseDir async {
    final support = await getApplicationSupportDirectory();
    final directory = Directory('${support.path}${Platform.pathSeparator}arthromind');
    if (await directory.exists() == false) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  static Future<File> get jsonFile async {
    final directory = await baseDir;
    return File('${directory.path}${Platform.pathSeparator}patients.json');
  }

  static Future<String> keepXray(String sourcePath, String patientId, {String side = "other"}) async {
    final source = File(sourcePath);
    if (await source.exists() == false) {
      throw const FileSystemException('X-ray image does not exist');
    }
    if (await source.length() > 8 * 1024 * 1024) {
      throw const FormatException('X-ray image exceeds 8 MB');
    }
    final ext = sourcePath.toLowerCase().split('.').last;
    if (['jpg', 'jpeg', 'png', 'webp'].contains(ext) == false) {
      throw const FormatException('Use JPG, PNG, or WEBP image');
    }
    final base = await baseDir;
    final folder = Directory('${base.path}${Platform.pathSeparator}xrays');
    if (await folder.exists() == false) {
      await folder.create(recursive: true);
    }
    final name = '${patientId}_${side}_${DateTime.now().microsecondsSinceEpoch}.$ext';
    final target = File('${folder.path}${Platform.pathSeparator}$name');
    await source.copy(target.path);
    return target.path;
  }
}

class LabRecord {
  final DateTime date;
  final double anxA1PgMl; // pg/mL, not ng/mL
  final double das28;

  const LabRecord({
    required this.date,
    required this.anxA1PgMl,
    required this.das28,
  });

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'anxA1PgMl': anxA1PgMl,
    'das28': das28,
  };

  factory LabRecord.fromJson(Map<String, dynamic> map) => LabRecord(
    date: DateTime.parse(map['date'].toString()),
    anxA1PgMl: (map['anxA1PgMl'] as num).toDouble(),
    das28: (map['das28'] as num).toDouble(),
  );
}

class Patient {
  final String id;
  final String fullName;
  final DateTime birthDate;
  final String gender;
  final String phone;
  final int diseaseYears;
  final int diseaseMonths;
  final bool antiCcpPositive;
  final bool rfPositive;
  final bool erosions;
  final List<LabRecord> records;

  // Old one-image records remain readable, but side cannot safely be inferred.
  String? xrayImagePath; // legacy image, NOT included in bilateral scoring
  String? rightHandXrayPath;
  String? leftHandXrayPath;
  String? ultrasoundImagePath;
  String? mriImagePath;
  String? xrayAiAnalysis;
  DateTime? xrayAiAnalysisAt;
  String? steinbrockerStage; // AI suggestion, not reviewed diagnosis
  List<int?> aiLarsenSuggestions = List<int?>.filled(18, null);
  List<AiJointFinding> aiJointFindings = [];
  final List<int?> larsenScores;


  Patient({
    required this.id,
    required this.fullName,
    required this.birthDate,
    required this.gender,
    required this.phone,
    required this.diseaseYears,
    required this.diseaseMonths,
    required this.antiCcpPositive,
    required this.rfPositive,
    required this.erosions,
    required this.records,
    this.xrayImagePath,
    this.rightHandXrayPath,
    this.leftHandXrayPath,
    this.ultrasoundImagePath,
    this.mriImagePath,
    this.xrayAiAnalysis,
    this.xrayAiAnalysisAt,
    this.steinbrockerStage,
    List<int?>? reviewedLarsenScores,
    List<int?>? suggestedLarsenScores,
    List<AiJointFinding>? jointFindings,
  }) : larsenScores = List<int?>.from(
          reviewedLarsenScores ?? List<int?>.filled(18, null),
        ) {
    aiLarsenSuggestions = List<int?>.from(
      suggestedLarsenScores ?? List<int?>.filled(18, null),
    );
    aiJointFindings = jointFindings ?? [];
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'fullName': fullName,
    'birthDate': birthDate.toIso8601String(),
    'gender': gender,
    'phone': phone,
    'diseaseYears': diseaseYears,
    'diseaseMonths': diseaseMonths,
    'antiCcpPositive': antiCcpPositive,
    'rfPositive': rfPositive,
    'erosions': erosions,
    'records': records.map((r) => r.toJson()).toList(),
    'xrayImagePath': xrayImagePath,
    'rightHandXrayPath': rightHandXrayPath,
    'leftHandXrayPath': leftHandXrayPath,
    'ultrasoundImagePath': ultrasoundImagePath,
    'mriImagePath': mriImagePath,
    'xrayAiAnalysis': xrayAiAnalysis,
    'xrayAiAnalysisAt': xrayAiAnalysisAt?.toIso8601String(),
    'steinbrockerStage': steinbrockerStage,
    'reviewedLarsenScores': larsenScores,
    'suggestedLarsenScores': aiLarsenSuggestions,
    'jointFindings': aiJointFindings.map((j) => j.toJson()).toList(),
  };

  factory Patient.fromJson(Map<String, dynamic> map) {
    List<int?> scores(String key) {
      final raw = map[key];
      final list = List<int?>.filled(18, null);
      if (raw is List) {
        for (var i = 0; i < 18 && i < raw.length; i++) {
          final value = raw[i];
          if (value is int && value >= 0 && value <= 5) list[i] = value;
        }
      }
      return list;
    }
    final records = (map['records'] as List<dynamic>)
        .map((v) => LabRecord.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList();
    if (records.isEmpty) throw const FormatException('Patient has no records');
    final jointFindings = <AiJointFinding>[];
    for (final raw in (map['jointFindings'] as List<dynamic>? ?? [])) {
      try {
        jointFindings.add(AiJointFinding.fromJson(Map<String, dynamic>.from(raw as Map)));
      } catch (_) {
        // Ignore malformed persisted AI items; never invent scores.
      }
    }
    return Patient(
      id: map['id'].toString(),
      fullName: map['fullName'].toString(),
      birthDate: DateTime.parse(map['birthDate'].toString()),
      gender: map['gender'].toString(),
      phone: map['phone'].toString(),
      diseaseYears: (map['diseaseYears'] as num).toInt(),
      diseaseMonths: (map['diseaseMonths'] as num).toInt(),
      antiCcpPositive: map['antiCcpPositive'] == true,
      rfPositive: map['rfPositive'] == true,
      erosions: map['erosions'] == true,
      records: records,
      xrayImagePath: map['xrayImagePath'] as String?,
      rightHandXrayPath: map['rightHandXrayPath'] as String?,
      leftHandXrayPath: map['leftHandXrayPath'] as String?,
      ultrasoundImagePath: map['ultrasoundImagePath'] as String?,
      mriImagePath: map['mriImagePath'] as String?,
      xrayAiAnalysis: map['xrayAiAnalysis'] as String?,
      xrayAiAnalysisAt: map['xrayAiAnalysisAt'] == null
          ? null : DateTime.parse(map['xrayAiAnalysisAt'].toString()),
      steinbrockerStage: map['steinbrockerStage'] as String?,
      reviewedLarsenScores: scores('reviewedLarsenScores'),
      suggestedLarsenScores: scores('suggestedLarsenScores'),
      jointFindings: jointFindings,
    );
  }

  LabRecord get latest => records.first;
  int get age {
    final now = DateTime.now();
    var age = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      age -= 1;
    }
    return age;
  }

  ActivityLevel get activity {
    if (latest.das28 < 2.6) return ActivityLevel.remission;
    if (latest.das28 <= 3.2) return ActivityLevel.low;
    if (latest.das28 <= 5.1) return ActivityLevel.medium;
    return ActivityLevel.high;
  }

  String get anxRangeKey {
    if (latest.anxA1PgMl < 880) return 'belowRange';
    if (latest.anxA1PgMl > 8000) return 'aboveRange';
    return 'inRange';
  }

  int get aiAssessedJointCount =>
      aiLarsenSuggestions.where((score) => score != null).length;

  int? get aiLarsenTotal {
    if (aiLarsenSuggestions.length != 18 || aiAssessedJointCount != 18) {
      return null;
    }
    return aiLarsenSuggestions.fold<int>(0, (sum, score) => sum + score!);
  }

  double? get aiLarsenPercent {
    final value = aiLarsenTotal;
    return value == null ? null : 100 * value / 90;
  }

  String? get aiLarsenGrade => gradeForTotal(aiLarsenTotal);

  static String? gradeForTotal(int? value) {
    if (value == null || value < 0 || value > 90) return null;
    if (value == 0) return '0';
    if (value <= 18) return 'I';
    if (value <= 36) return 'II';
    if (value <= 54) return 'III';
    if (value <= 72) return 'IV';
    return 'V';
  }

  int? get larsenTotal {
    if (larsenScores.any((score) => score == null)) return null;
    return larsenScores.fold<int>(0, (sum, score) => sum + score!);
  }

  double? get larsenPercent {
    final total = larsenTotal;
    return total == null ? null : total / 90 * 100;
  }

  String? get larsenGrade => gradeForTotal(larsenTotal);

  // The source table describes three bands, but says nothing about discordant
  // values (e.g., high DAS28 + normal ANXA1). In those cases return null.
  // Boundary overlaps at 20% and 60% are resolved in favor of the lower band.
  String? get researchRemodelingGroup {
    final percent = larsenPercent;
    if (percent == null) return null;
    final anx = latest.anxA1PgMl;
    final das = latest.das28;
    if (percent <= 20 && anx >= 880 && anx <= 8000 && das <= 3.2) {
      return 'low';
    }
    if (percent > 20 && percent <= 60 && anx < 880 && das > 3.2 && das <= 5.1) {
      return 'medium';
    }
    if (percent > 60 && anx < 880 && das > 5.1) {
      return 'high';
    }
    return null;
  }
}

class AiChatMessage {
  final bool isUser;
  final String text;
  const AiChatMessage({required this.isUser, required this.text});
}

class ArthroMindState extends ChangeNotifier {
  bool storageInitializing = true;
  String? storageInitializationError;

  Future<void> initializeStorage() async {
    storageInitializing = true;
    storageInitializationError = null;
    notifyListeners();

    try {
      if (kIsWeb) {
        throw UnsupportedError(
          'Hozirgi main.dart Android uchun yozilgan: dart:io File va '
          'path_provider.getApplicationSupportDirectory() Chrome/Web '
          'platformasida ishlamaydi. Android qurilmada ishga tushiring.',
        );
      }
      await loadSavedPatients();
    } catch (error, stackTrace) {
      storageInitializationError = '$error';
      debugPrint('ArthroMind storage initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      storageInitializing = false;
      notifyListeners();
    }
  }

  AppLanguage language = AppLanguage.uz;
  int navIndex = 0;
  Patient? selectedPatient;
  bool aiLoading = false;
  bool aiChatLoading = false;
  String aiResult = '';
  String? xrayAnalyzingPatientId;

  final TextEditingController aiQuestionController = TextEditingController();
  final Map<String, List<AiChatMessage>> _chats = {};

  // Example-only records, all ANXA1 values converted from ng/mL to pg/mL.
  final List<Patient> patients = [
    Patient(
      id: '136484', fullName: 'Karimov Aziz',
      birthDate: DateTime(1981, 4, 14), gender: 'male',
      phone: '+998 90 123 45 67', diseaseYears: 3, diseaseMonths: 2,
      antiCcpPositive: true, rfPositive: true, erosions: true,
      records: [
        LabRecord(date: DateTime(2024, 5, 12), anxA1PgMl: 3940, das28: 5.6),
        LabRecord(date: DateTime(2024, 2, 15), anxA1PgMl: 5210, das28: 4.9),
        LabRecord(date: DateTime(2023, 11, 10), anxA1PgMl: 6780, das28: 4.4),
        LabRecord(date: DateTime(2023, 8, 12), anxA1PgMl: 8220, das28: 3.9),
      ],
    ),
    Patient(
      id: '136485', fullName: 'Rasulova Madina',
      birthDate: DateTime(1990, 9, 3), gender: 'female',
      phone: '+998 93 222 33 44', diseaseYears: 1, diseaseMonths: 6,
      antiCcpPositive: true, rfPositive: false, erosions: false,
      records: [
        LabRecord(date: DateTime(2024, 5, 10), anxA1PgMl: 5800, das28: 4.1),
      ],
    ),
    Patient(
      id: '136486', fullName: 'Usmonov Bekzod',
      birthDate: DateTime(1977, 1, 22), gender: 'male',
      phone: '+998 99 777 12 12', diseaseYears: 6, diseaseMonths: 0,
      antiCcpPositive: false, rfPositive: false, erosions: false,
      records: [
        LabRecord(date: DateTime(2024, 5, 5), anxA1PgMl: 7800, das28: 2.7),
      ],
    ),
  ];

  ArthroMindState() {
    selectedPatient = patients.first;
  }

  Future<void> loadSavedPatients() async {
    final file = await ArthroMindStorage.jsonFile;
    if (await file.exists() == false) return;
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! List) throw const FormatException('Invalid patient storage');
    final restored = decoded
        .map((raw) => Patient.fromJson(Map<String, dynamic>.from(raw as Map)))
        .toList();
    patients..clear()..addAll(restored);
    selectedPatient = patients.isEmpty ? null : patients.first;
    notifyListeners();
  }

  Future<void> _lastSave = Future<void>.value();

  Future<void> persistPatients() {
    final snapshot = jsonEncode(patients.map((p) => p.toJson()).toList());
    final pending = _lastSave.then((_) async {
      final file = await ArthroMindStorage.jsonFile;
      final temporary = File('${file.path}.tmp');
      await temporary.writeAsString(snapshot, flush: true);
      await temporary.rename(file.path);
    });
    // Even a failed write must not block future saves.
    _lastSave = pending.catchError((Object error) {});
    return pending;
  }

  // Both X-rays are copied from image_picker cache into app support storage.
  // If either copy or database write fails, newly copied files are rolled back.
  Future<void> registerPatient(
    Patient patient, String rightSourcePath, String leftSourcePath,
  ) async {
    final createdPaths = <String>[];
    try {
      final right = await ArthroMindStorage.keepXray(
        rightSourcePath, patient.id, side: 'right');
      createdPaths.add(right);
      final left = await ArthroMindStorage.keepXray(
        leftSourcePath, patient.id, side: 'left');
      createdPaths.add(left);
      patient.rightHandXrayPath = right;
      patient.leftHandXrayPath = left;
      patients.insert(0, patient);
      try {
        await persistPatients();
      } catch (_) {
        patients.remove(patient);
        rethrow;
      }
      selectPatient(patient);
    } catch (_) {
      for (final path in createdPaths) {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
      rethrow;
    }
  }

  void _clearXrayAssessments(Patient patient) {
    patient.xrayAiAnalysis = null;
    patient.xrayAiAnalysisAt = null;
    patient.steinbrockerStage = null;
    patient.aiLarsenSuggestions = List<int?>.filled(18, null);
    patient.aiJointFindings.clear();
    for (int i = 0; i < 18; i++) patient.larsenScores[i] = null;
  }

  Future<void> setHandXray(
    Patient patient, {required bool rightHand, required String path}
  ) async {
    if (isXrayAnalyzing(patient)) {
      throw StateError(tr('analyzing'));
    }
    final stored = await ArthroMindStorage.keepXray(
      path, patient.id, side: rightHand ? 'right' : 'left');
    final old = rightHand ? patient.rightHandXrayPath : patient.leftHandXrayPath;
    if (rightHand) {
      patient.rightHandXrayPath = stored;
    } else {
      patient.leftHandXrayPath = stored;
    }
    final oldAnalysis = patient.xrayAiAnalysis;
    final oldAt = patient.xrayAiAnalysisAt;
    final oldStage = patient.steinbrockerStage;
    final oldSuggestions = List<int?>.from(patient.aiLarsenSuggestions);
    final oldFindings = List<AiJointFinding>.from(patient.aiJointFindings);
    final oldReviewed = List<int?>.from(patient.larsenScores);
    _clearXrayAssessments(patient);
    notifyListeners();
    try {
      await persistPatients();
    } catch (_) {
      if (rightHand) {
        patient.rightHandXrayPath = old;
      } else {
        patient.leftHandXrayPath = old;
      }
      patient.xrayAiAnalysis = oldAnalysis;
      patient.xrayAiAnalysisAt = oldAt;
      patient.steinbrockerStage = oldStage;
      patient.aiLarsenSuggestions = oldSuggestions;
      patient.aiJointFindings = oldFindings;
      for (var i = 0; i < 18; i++) patient.larsenScores[i] = oldReviewed[i];
      notifyListeners();
      final storedFile = File(stored);
      if (await storedFile.exists()) await storedFile.delete();
      rethrow;
    }
    // Remove superseded files only after the JSON update succeeds.
    if (old != null && old != stored) {
      final file = File(old);
      if (await file.exists()) {
        try { await file.delete(); } catch (_) { /* non-fatal cleanup */ }
      }
    }
  }

  String tr(String key) => T.of(language, key);
  void setLanguage(AppLanguage value) { language = value; notifyListeners(); }
  void setNav(int value) { navIndex = value; notifyListeners(); }
  void selectPatient(Patient patient) {
    selectedPatient = patient;
    aiQuestionController.clear();
    notifyListeners();
  }
  void addPatient(Patient patient) {
    patients.insert(0, patient);
    selectPatient(patient);
  }

  int countActivity(ActivityLevel level) =>
      patients.where((p) => p.activity == level).length;
  double get averageAnxa1 => patients.isEmpty
      ? 0
      : patients.fold<double>(0, (sum, p) => sum + p.latest.anxA1PgMl) /
          patients.length;

  Future<void> setLarsenScore(Patient patient, int index, int? value) async {
    if (index < 0 || index >= 18) return;
    if (value != null && (value < 0 || value > 5)) return;
    final previous = patient.larsenScores[index];
    patient.larsenScores[index] = value;
    notifyListeners();
    try {
      await persistPatients();
    } catch (_) {
      patient.larsenScores[index] = previous;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> setOtherImage(Patient patient, int tab, String path) async {
    if (tab != 2 && tab != 3) return;
    final storedPath = await ArthroMindStorage.keepXray(
      path, patient.id, side: tab == 2 ? 'ultrasound' : 'mri');
    if (tab == 2) {
      patient.ultrasoundImagePath = storedPath;
    } else {
      patient.mriImagePath = storedPath;
    }
    notifyListeners();
    await persistPatients();
  }

  List<AiChatMessage> chatFor(Patient patient) =>
      _chats.putIfAbsent(patient.id, () => []);
  void clearAiChat(Patient patient) {
    chatFor(patient).clear();
    aiQuestionController.clear();
    notifyListeners();
  }

  Future<http.Response> _postOpenAI(Map<String, dynamic> payload) async {
    final key = dotenv.env['OPENAI_API_KEY']?.trim() ?? '';
    if (key.isEmpty) throw StateError(tr('apiMissing'));
    // DEMO ONLY. Replace with an authenticated backend before real deployment.
    return http.post(
      Uri.parse('https://api.openai.com/v1/chat/completions'),
      headers: {
        'Authorization': 'Bearer $key',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 75));
  }

  String _answerFromResponse(http.Response response) {
    if (response.statusCode != 200) {
      // Avoid exposing raw API responses and tokens to a clinical UI.
      throw StateError('${tr('aiError')} (HTTP ${response.statusCode})');
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = decoded['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) throw FormatException(tr('aiError'));
    final choice = choices.first as Map<String, dynamic>;
    final message = choice['message'] as Map<String, dynamic>?;
    final answer = message?['content'];
    if (answer is! String || answer.trim().isEmpty) {
      throw FormatException(tr('aiError'));
    }
    return answer.trim();
  }

  // Personal identifiers are deliberately omitted from the context sent to AI.
  String _patientResearchContext(Patient p) => '''
Research case (no direct identifiers):
Age: ${p.age}; sex: ${p.gender}
Disease duration: ${p.diseaseYears} years, ${p.diseaseMonths} months
ANXA1: ${p.latest.anxA1PgMl.toStringAsFixed(0)} pg/mL
DAS28 (variant/formula not independently verified): ${p.latest.das28}
Anti-CCP positive: ${p.antiCcpPositive}; RF positive: ${p.rfPositive}
Erosions entered by clinician: ${p.erosions}
AI-suggested Steinbrocker stage (not validated): ${p.steinbrockerStage ?? 'unknown'}
Right-hand X-ray available: ${p.rightHandXrayPath != null}; left-hand X-ray available: ${p.leftHandXrayPath != null}
AI-suggested Larsen total (unverified, only if all 18 visible): ${p.aiLarsenTotal ?? 'incomplete'}
Clinician-entered Larsen total (18 x 0–5, only if complete): ${p.larsenTotal?.toString() ?? 'not complete'}
Research remodeling category (only concordant criteria): ${p.researchRemodelingGroup ?? 'unclassified'}
ANXA1 document interval: 880–8000 pg/mL, with a contradictory second threshold line. Do not use this as a validated diagnostic threshold.
Research protocol is not a validated clinical prescribing rule.
''';

  Future<void> askAi({required Patient patient, String? predefinedQuestion}) async {
    if (aiChatLoading) return;
    final question = predefinedQuestion?.trim().isNotEmpty == true
        ? predefinedQuestion!.trim() : aiQuestionController.text.trim();
    if (question.isEmpty) return;

    final chat = chatFor(patient);
    final previous = chat.reversed.take(8).toList().reversed.toList();
    chat.add(AiChatMessage(isUser: true, text: question));
    aiQuestionController.clear();
    aiChatLoading = true;
    notifyListeners();
    try {
      final response = await _postOpenAI({
        'model': 'gpt-4o-mini', 'temperature': 0.2, 'max_tokens': 850,
        'messages': [
          {
            'role': 'system',
            'content': '''You are a cautious physician-facing research assistant.
Answer entirely in ${language.instructionName}. Explain the supplied indicators.
Do not claim that AI can diagnose disease or assign a reliable Steinbrocker/Larsen grade without qualified review.
Distinguish disease activity from structural damage.
The document describes three bands, but has no rule for discordant measures. Never invent one.
Do not prescribe drugs, doses, or treatment changes. No direct patient identifiers are supplied.''',
          },
          {'role': 'system', 'content': _patientResearchContext(patient)},
          ...previous.map((m) => {
                'role': m.isUser ? 'user' : 'assistant',
                'content': m.text,
              }),
          {'role': 'user', 'content': question},
        ],
      });
      chat.add(AiChatMessage(isUser: false, text: _answerFromResponse(response)));
    } catch (error) {
      chat.add(AiChatMessage(isUser: false, text: '${tr('aiError')} $error'));
    } finally {
      aiChatLoading = false;
      notifyListeners();
    }
  }

  bool isXrayAnalyzing(Patient patient) => xrayAnalyzingPatientId == patient.id;

  String _imageMime(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  Future<void> analyzeXray(Patient patient) async {
    final rightPath = patient.rightHandXrayPath;
    final leftPath = patient.leftHandXrayPath;
    if (rightPath == null || leftPath == null ||
        await File(rightPath).exists() == false ||
        await File(leftPath).exists() == false) {
      patient.xrayAiAnalysis = tr('bothXraysRequired');
      notifyListeners();
      return;
    }
    if (xrayAnalyzingPatientId != null) return;
    xrayAnalyzingPatientId = patient.id;
    // Provisional AI suggestions are recalculated every run, but manual clinician
    // scores are deliberately NOT copied or overwritten by an AI response.
    patient.xrayAiAnalysis = null;
    patient.steinbrockerStage = null;
    patient.aiLarsenSuggestions = List<int?>.filled(18, null);
    patient.aiJointFindings.clear();
    notifyListeners();
    try {
      Future<String> asDataUrl(String path) async {
        final file = File(path);
        if (await file.length() > 8 * 1024 * 1024) {
          throw StateError(tr('imageTooBig'));
        }
        return 'data:${_imageMime(path)};base64,${base64Encode(await file.readAsBytes())}';
      }
      final rightData = await asDataUrl(rightPath);
      final leftData = await asDataUrl(leftPath);
      final response = await _postOpenAI({
        'model': 'gpt-4o-mini',
        'temperature': 0.1,
        'max_tokens': 3500,
        'response_format': {'type': 'json_object'},
        'messages': [
          {
            'role': 'system',
            'content': '''You are an experimental visual observation assistant for
rheumatology research. You are NOT a radiologist. Findings are provisional and
require qualified radiologist or rheumatologist review. Never claim clinical validity.
The user has supplied TWO DIFFERENT photos of radiographic films: IMAGE A = RIGHT
hand (R), IMAGE B = LEFT hand (L). Do not mirror or swap sides. Verify laterality
from visible markers when possible. Glare, blur, film photographs, text overlays,
orientation and incomplete joints may make grading impossible.
Return only a JSON object containing:
  stage: "I" | "II" | "III" | "IV" | "undetermined",
  quality: free text, right_quality: free text, left_quality: free text,
  osteoporosis: free text, narrowing: free text,
  erosions: free text, ankylosis: free text,
  explanation: free text, limitations: free text,
  joints: array of exactly 18 objects.
All free text must be entirely in ${language.instructionName}.
Study-supplied Steinbrocker criteria:
I: periarticular osteoporosis (without definite erosions).
II: osteoporosis with joint-space narrowing and isolated erosions.
III: osteoporosis with joint-space narrowing and multiple erosions.
IV: advanced erosive/destructive changes and ankylosis.
These are project-supplied research descriptions. Do not force a stage. If the
image evidence does not clearly support a stage, return "undetermined".
A normal image must NOT be automatically called stage I.

The dissertation's RESEARCH Larsen 0..5 descriptions (not a validated AI rubric):
0: no obvious radiographic change.
1: soft-tissue swelling/periarticular osteoporosis and possibly slight
   joint-space narrowing, without definite erosion.
2: visible small erosions and narrowing, limited destruction.
3: moderate erosive damage and marked narrowing.
4: severe destruction, marked narrowing and/or deformity.
5: near-complete or complete articular destruction, dislocation or ankylosis.
DO NOT quantify an erosion percentage from a low-quality photograph.
If laterality markers contradict the upload slot (R vs L), do not score
that image's joint slots; report the mismatch and request corrected images.

The dissertation requests 18 joints but does NOT specify which 18. The app
uses this explicitly PROVISIONAL slot mapping, pending investigator approval:
${List.generate(18, (i) => '${i + 1}. ${kResearchJoints[i]}').join('\n')}

Return joints with EXACTLY these unique slots, each shaped as:
{"index": 1..18, "joint": "exact joint label", "assessable": true/false,
 "score": integer 0..5 or null, "observation": "brief visible feature or reason for null"}.
Score EACH joint separately, using the supplied research prototype's tentative
Larsen 0..5 scale, only when its particular joint is clearly visible,
localized, and has enough detail to reasonably assess structural damage.
If a joint is ambiguous, obstructed, overexposed, not visible, or uncertain,
use assessable=false and score=null. Do not fill scores merely to reach 18.
Never derive individual scores from DAS28, ANXA1, or typical RA patterns.
Do not invent erosions, ankylosis, or exact joint scores. No medication advice.
A total/percent/stage can be derived by the app only when all 18 joints
receive assessable grades and is still UNVERIFIED until specialist review.'''
          },
          {
            'role': 'user',
            'content': [
              {
                'type': 'text',
                'text': 'IMAGE A (first): RIGHT hand, R. IMAGE B (second): LEFT hand, L. Evaluate matching individual joint slots for each hand and Steinbrocker stage only when visible, returning structured JSON. Both photos may be unsuitable for confident grading.',
              },
              {'type': 'image_url', 'image_url': {'url': rightData, 'detail': 'high'}},
              {'type': 'image_url', 'image_url': {'url': leftData, 'detail': 'high'}},
            ],
          },
        ],
      });
      // A photo may have been replaced while awaiting the network response.
      if (patient.rightHandXrayPath != rightPath ||
          patient.leftHandXrayPath != leftPath) return;
      final raw = _answerFromResponse(response);
      final result = jsonDecode(raw) as Map<String, dynamic>;
      final candidate = result['stage']?.toString();
      const acceptedStages = {'I', 'II', 'III', 'IV'};
      patient.steinbrockerStage =
          acceptedStages.contains(candidate) ? candidate : null;
      String field(String key) => result[key]?.toString() ?? tr('cannotAssess');
      patient.xrayAiAnalysis = '''${tr('steinbrocker')}: ${patient.steinbrockerStage ?? tr('cannotAssess')}

R: ${field('right_quality')}
L: ${field('left_quality')}
${tr('xray')}: ${field('quality')}
Osteoporosis: ${field('osteoporosis')}
Joint-space narrowing: ${field('narrowing')}
Erosions: ${field('erosions')}
Ankylosis: ${field('ankylosis')}

${field('explanation')}

${field('limitations')}''';
      final proposed = result['joints'];
      if (proposed is List && proposed.length == 18) {
        final byIndex = <int, AiJointFinding>{};
        for (final rawJoint in proposed) {
          final finding = AiJointFinding.parse(rawJoint);
          if (finding != null && byIndex.containsKey(finding.index) == false) {
            byIndex[finding.index] = finding;
          }
        }
        patient.aiJointFindings = List.generate(18, (index) =>
            byIndex[index] ?? AiJointFinding(
              index: index, score: null,
              observation: tr('cannotAssess')));
        patient.aiLarsenSuggestions = patient.aiJointFindings
            .map((finding) => finding.score).toList();
      } else {
        patient.aiJointFindings = [];
        patient.aiLarsenSuggestions = List<int?>.filled(18, null);
      }
      patient.xrayAiAnalysisAt = DateTime.now();
    } catch (error) {
      if (patient.rightHandXrayPath == rightPath &&
          patient.leftHandXrayPath == leftPath) {
        patient.xrayAiAnalysis = '${tr('aiError')} $error';
      }
    } finally {
      try { await persistPatients(); } catch (_) { /* handled in UI notice */ }
      xrayAnalyzingPatientId = null;
      notifyListeners();
    }
  }

  Future<void> generateAiAnalysis(Patient patient) async {
    if (aiLoading) return;
    aiLoading = true;
    aiResult = '';
    notifyListeners();
    try {
      final response = await _postOpenAI({
        'model': 'gpt-4o-mini', 'temperature': 0.2, 'max_tokens': 700,
        'messages': [
          {
            'role': 'system',
            'content': 'Respond in ${language.instructionName}. Provide a short, cautious, non-diagnostic explanation of rheumatoid arthritis research indicators. Never prescribe drugs or doses. Do not invent prognosis or conflate DAS28 disease activity with structural damage. Clearly identify unverified AI image findings and unvalidated research rules.',
          },
          {'role': 'user', 'content': _patientResearchContext(patient)},
        ],
      });
      aiResult = _answerFromResponse(response);
    } catch (error) {
      aiResult = '${tr('aiError')} $error';
    } finally {
      aiLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    aiQuestionController.dispose();
    super.dispose();
  }
}

// ------------------------- Shared UI ---------------------------------------
class AppCard extends StatelessWidget {
  final Widget child;
  const AppCard({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE7EAEE)),
    ),
    child: child,
  );
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(text,
    style: const TextStyle(color: kInk, fontSize: 18, fontWeight: FontWeight.w900));
}

class InfoWarning extends StatelessWidget {
  final String text;
  const InfoWarning(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4DD),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(text, style: const TextStyle(fontSize: 11, height: 1.45, fontWeight: FontWeight.w600)),
  );
}

class LanguageMenu extends StatelessWidget {
  final bool light;
  const LanguageMenu({super.key, this.light = false});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    return PopupMenuButton<AppLanguage>(
      initialValue: vm.language,
      onSelected: vm.setLanguage,
      icon: Icon(Icons.language, color: light ? Colors.white : kInk),
      itemBuilder: (_) => AppLanguage.values.map((lang) => PopupMenuItem(
        value: lang,
        child: Row(children: [
          SizedBox(width: 28, child: lang == vm.language ? const Icon(Icons.check, size: 18) : null),
          Text(lang.label),
        ]),
      )).toList(),
    );
  }
}

class MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  const MetricCard({
    super.key, required this.title, required this.value,
    required this.icon, this.color = kInk,
  });
  @override
  Widget build(BuildContext context) => AppCard(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 23),
        const SizedBox(height: 13),
        Text(title, maxLines: 2, style: const TextStyle(color: kMuted, fontSize: 11)),
        const SizedBox(height: 5),
        Text(value, style: TextStyle(color: color, fontSize: 26, fontWeight: FontWeight.w900)),
      ]),
    ),
  );
}

class ValueBox extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final Color color;
  const ValueBox({
    super.key, required this.title, required this.value,
    required this.subtitle, this.color = kInk,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: kBackground, borderRadius: BorderRadius.circular(13)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
      const SizedBox(height: 7),
      FittedBox(
        alignment: Alignment.centerLeft, fit: BoxFit.scaleDown,
        child: Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: kInk)),
      ),
      const SizedBox(height: 5),
      Text(subtitle, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w700)),
    ]),
  );
}

String formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

// ------------------------- Navigation / Home -------------------------------
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    return Scaffold(
      backgroundColor: const Color(0xFF12171D),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        child: Column(children: [
          const Align(alignment: Alignment.centerRight, child: LanguageMenu(light: true)),
          const Spacer(),
          Container(
            width: 126, height: 126,
            decoration: BoxDecoration(
              color: const Color(0xFF1F2A34), shape: BoxShape.circle,
              border: Border.all(color: Colors.white24),
            ),
            child: const Icon(Icons.accessibility_new_rounded, color: Colors.white, size: 73),
          ),
          const SizedBox(height: 22),
          const Text('ArthroMind',
            style: TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          Text(vm.tr('welcomeSub'), textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFBCC4CD), height: 1.5)),
          const Spacer(),
          SizedBox(
            width: double.infinity, height: 54,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: kInk),
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const MainShell())),
              child: Text(vm.tr('login'), style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: 10),
          Text(vm.tr('register'), style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      )),
    );
  }
}

class MainShell extends StatelessWidget {
  const MainShell({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    return Scaffold(
      body: IndexedStack(index: vm.navIndex, children: const [
        DashboardPage(), PatientsPage(), AddPatientPage(), AnalysisPage(), ProfilePage(),
      ]),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE7EAEE)))),
          child: Row(children: [
            _navItem(context, 0, Icons.home_outlined, vm.tr('home')),
            _navItem(context, 1, Icons.people_outline, vm.tr('patients')),
            Expanded(child: IconButton.filled(
              tooltip: vm.tr('add'),
              onPressed: () => vm.setNav(2),
              icon: const Icon(Icons.add, size: 28),
              style: IconButton.styleFrom(backgroundColor: kInk, foregroundColor: Colors.white),
            )),
            _navItem(context, 3, Icons.analytics_outlined, vm.tr('analysis')),
            _navItem(context, 4, Icons.person_outline, vm.tr('profile')),
          ]),
        ),
      ),
    );
  }

  Widget _navItem(BuildContext context, int index, IconData icon, String text) {
    final vm = context.read<ArthroMindState>();
    final active = vm.navIndex == index;
    return Expanded(child: InkWell(
      onTap: () => vm.setNav(index),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 22, color: active ? kInk : kMuted),
          const SizedBox(height: 3),
          Text(text, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(color: active ? kInk : kMuted, fontSize: 10,
              fontWeight: active ? FontWeight.w900 : FontWeight.w500)),
        ]),
      ),
    ));
  }
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(vm.tr('hello'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
          Text(vm.tr('today'), style: const TextStyle(fontSize: 10, color: kMuted)),
        ]),
        actions: const [LanguageMenu()], centerTitle: false,
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(child: MetricCard(title: vm.tr('patients'),
            value: '${vm.patients.length}', icon: Icons.people_outline)),
          const SizedBox(width: 10),
          Expanded(child: MetricCard(title: vm.tr('high'),
            value: '${vm.countActivity(ActivityLevel.high)}',
            icon: Icons.warning_amber_outlined, color: kRed)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: MetricCard(title: vm.tr('medium'),
            value: '${vm.countActivity(ActivityLevel.medium)}',
            icon: Icons.timelapse, color: kAmber)),
          const SizedBox(width: 10),
          Expanded(child: MetricCard(title: vm.tr('low'),
            value: '${vm.countActivity(ActivityLevel.low) + vm.countActivity(ActivityLevel.remission)}',
            icon: Icons.health_and_safety_outlined, color: kGreen)),
        ]),
        const SizedBox(height: 14),
        AppCard(child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('ANXA1', style: TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            Text('${vm.averageAnxa1.toStringAsFixed(0)} pg/mL',
              style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w900)),
            Text(vm.tr('anxStatus'), style: const TextStyle(fontSize: 11, color: kMuted)),
          ]),
        )),
        const SizedBox(height: 14),
        InfoWarning(vm.tr('disclaimer')),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: SectionTitle(vm.tr('patients'))),
          TextButton(onPressed: () => vm.setNav(1), child: Text(vm.tr('analysis'))),
        ]),
        ...vm.patients.take(3).map((p) => Padding(
          padding: const EdgeInsets.only(bottom: 9), child: PatientCard(patient: p))),
      ]),
    );
  }
}

class PatientsPage extends StatefulWidget {
  const PatientsPage({super.key});
  @override
  State<PatientsPage> createState() => _PatientsPageState();
}
class _PatientsPageState extends State<PatientsPage> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    final filtered = vm.patients.where((p) =>
      p.fullName.toLowerCase().contains(query.toLowerCase().trim()) ||
      p.id.contains(query.trim())).toList();
    return Scaffold(
      appBar: AppBar(title: Text(vm.tr('patients'),
        style: const TextStyle(fontWeight: FontWeight.w900)),
        actions: const [LanguageMenu()]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(onChanged: (value) => setState(() => query = value),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search),
            hintText: vm.tr('search'))),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => vm.setNav(2), icon: const Icon(Icons.add),
          label: Text(vm.tr('add')),
          style: FilledButton.styleFrom(minimumSize: const Size(double.infinity, 48),
            backgroundColor: kInk),
        ),
        const SizedBox(height: 16),
        ...filtered.map((p) => Padding(
          padding: const EdgeInsets.only(bottom: 10), child: PatientCard(patient: p))),
      ]),
    );
  }
}

class PatientCard extends StatelessWidget {
  final Patient patient;
  const PatientCard({super.key, required this.patient});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    final activity = patient.activity;
    return AppCard(child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        vm.selectPatient(patient);
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PatientProfilePage(patient: patient)));
      },
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(children: [
          CircleAvatar(
            radius: 23, backgroundColor: const Color(0xFFE8EDF3),
            child: Text(patient.fullName.split(' ').where((p) => p.isNotEmpty)
              .take(2).map((p) => p.substring(0, 1)).join(),
              style: const TextStyle(fontWeight: FontWeight.w900, color: kInk)),
          ),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(patient.fullName, style: const TextStyle(fontWeight: FontWeight.w900)),
            Text('ID: ${patient.id} · ${patient.age}',
              style: const TextStyle(fontSize: 11, color: kMuted)),
          ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: activity.color.withAlpha(24), borderRadius: BorderRadius.circular(16)),
            child: Text(vm.tr(activity.key),
              style: TextStyle(color: activity.color, fontWeight: FontWeight.w800, fontSize: 10)),
          ),
          const Icon(Icons.chevron_right),
        ]),
      ),
    ));
  }
}

class PatientProfilePage extends StatelessWidget {
  final Patient patient;
  const PatientProfilePage({super.key, required this.patient});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    return Scaffold(
      appBar: AppBar(title: Text(vm.tr('patientProfile'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          const CircleAvatar(radius: 29, child: Icon(Icons.person, size: 32)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(patient.fullName, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            Text('ID: ${patient.id} · ${patient.age} · ${vm.tr(patient.gender)}',
              style: const TextStyle(fontSize: 11, color: kMuted)),
            Text('${patient.diseaseYears} ${vm.tr('years')} · ${patient.diseaseMonths} ${vm.tr('months')}',
              style: const TextStyle(fontSize: 11, color: kMuted)),
          ])),
        ]),
        const SizedBox(height: 16),
        UnifiedAssessmentCard(patient: patient, allowImageSelection: false),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () { vm.selectPatient(patient); vm.setNav(3); Navigator.pop(context); },
          icon: const Icon(Icons.analytics_outlined), label: Text(vm.tr('analysis')),
          style: FilledButton.styleFrom(minimumSize: const Size(double.infinity, 50),
            backgroundColor: kInk),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => VisualizationPage(patient: patient))),
          icon: const Icon(Icons.image_outlined), label: Text(vm.tr('visualization')),
        ),
      ]),
    );
  }
}

// ------------------------- Unified assessment ------------------------------
class HandXrayPreview extends StatelessWidget {
  final String title;
  final String? path;
  final VoidCallback? onTap;
  final bool busy;

  const HandXrayPreview({
    super.key, required this.title, this.path, this.onTap, this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final exists = path != null && File(path!).existsSync();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
      const SizedBox(height: 7),
      InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 160,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF18222D),
            borderRadius: BorderRadius.circular(14),
          ),
          child: exists
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.file(File(path!), width: double.infinity,
                    height: 160, fit: BoxFit.contain),
                )
              : const Icon(Icons.add_photo_alternate_outlined,
                  size: 44, color: Colors.white),
        ),
      ),
      if (onTap != null) ...[
        const SizedBox(height: 5),
        OutlinedButton.icon(
          onPressed: busy ? null : onTap,
          icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
          label: const Text('Upload', style: TextStyle(fontSize: 11)),
        ),
      ],
    ]);
  }
}

class UnifiedAssessmentCard extends StatefulWidget {
  final Patient patient;
  final bool allowImageSelection;
  const UnifiedAssessmentCard({
    super.key, required this.patient, this.allowImageSelection = true,
  });
  @override
  State<UnifiedAssessmentCard> createState() => _UnifiedAssessmentCardState();
}

class _UnifiedAssessmentCardState extends State<UnifiedAssessmentCard> {
  final ImagePicker picker = ImagePicker();
  String? imageError;

  Future<void> pickXray(bool rightHand) async {
    try {
      final selected = await picker.pickImage(source: ImageSource.gallery);
      if (selected == null || mounted == false) return;
      await context.read<ArthroMindState>().setHandXray(
        widget.patient, rightHand: rightHand, path: selected.path);
      if (mounted) setState(() => imageError = null);
    } catch (error) {
      if (mounted) setState(() => imageError = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    final patient = widget.patient;
    final right = patient.rightHandXrayPath;
    final left = patient.leftHandXrayPath;
    final rightReady = right != null && File(right).existsSync();
    final leftReady = left != null && File(left).existsSync();
    final busy = vm.isXrayAnalyzing(patient);
    return AppCard(child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle(vm.tr('unified')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: ValueBox(
            title: 'Anneksin A1 (ANXA1)',
            value: patient.latest.anxA1PgMl.toStringAsFixed(0),
            subtitle: '${vm.tr(patient.anxRangeKey)} · pg/mL',
            color: patient.anxRangeKey == 'inRange' ? kGreen : kAmber,
          )),
          const SizedBox(width: 10),
          Expanded(child: ValueBox(
            title: 'DAS28', value: patient.latest.das28.toStringAsFixed(2),
            subtitle: vm.tr(patient.activity.key), color: patient.activity.color,
          )),
        ]),
        const SizedBox(height: 15),
        Text(vm.tr('xray'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(vm.tr('bilateralInfo'),
          style: const TextStyle(fontSize: 11, color: kMuted)),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: HandXrayPreview(
            title: vm.tr('rightXray'), path: right, busy: busy,
            onTap: widget.allowImageSelection ? () => pickXray(true) : null,
          )),
          const SizedBox(width: 9),
          Expanded(child: HandXrayPreview(
            title: vm.tr('leftXray'), path: left, busy: busy,
            onTap: widget.allowImageSelection ? () => pickXray(false) : null,
          )),
        ]),
        if (patient.xrayImagePath != null &&
            right == null && left == null) ...[
          const SizedBox(height: 8),
          InfoWarning(vm.tr('legacyUnassigned')),
        ],
        if (widget.allowImageSelection) ...[
          const SizedBox(height: 6),
          Text(vm.tr('scoresReset'),
            style: const TextStyle(fontSize: 10, color: kMuted)),
        ],
        if (imageError != null) ...[
          const SizedBox(height: 5),
          Text(imageError!, style: const TextStyle(color: kRed, fontSize: 11)),
        ],
        const SizedBox(height: 11),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: busy || !rightReady || !leftReady ? null
            : () => vm.analyzeXray(patient),
          icon: busy
              ? const SizedBox(width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2,
                    color: Colors.white))
              : const Icon(Icons.auto_awesome),
          label: Text(busy ? vm.tr('analyzing')
              : patient.xrayAiAnalysis == null
                  ? vm.tr('analyzeXray') : vm.tr('reanalyzeXray')),
          style: FilledButton.styleFrom(backgroundColor: kInk,
            minimumSize: const Size(double.infinity, 48)),
        )),
        if (patient.xrayAiAnalysis != null) ...[
          const SizedBox(height: 14),
          Text(vm.tr('steinbrocker'),
            style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(patient.steinbrockerStage ?? vm.tr('cannotAssess'),
            style: const TextStyle(color: kInk, fontSize: 24,
              fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          SelectableText(patient.xrayAiAnalysis!,
            style: const TextStyle(fontSize: 12, height: 1.5)),
        ],
        const SizedBox(height: 12),
        InfoWarning(vm.tr('disclaimer')),
      ]),
    ));
  }
}

class LarsenEditor extends StatelessWidget {
  final Patient patient;
  const LarsenEditor({super.key, required this.patient});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    final total = patient.larsenTotal;
    final count = patient.larsenScores.where((value) => value != null).length;
    final hasSuggestions = patient.aiJointFindings.isNotEmpty;
    final findingByIndex = {for (final finding in patient.aiJointFindings)
      finding.index: finding};
    final assessableCount = patient.aiJointFindings
        .where((finding) => finding.score != null).length;
    return AppCard(child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle(vm.tr('larsen')),
        const SizedBox(height: 7),
        Text(vm.tr('larsenManual'), style: const TextStyle(fontSize: 12, color: kMuted)),
        const SizedBox(height: 11),
        Text(vm.tr('aiLarsenTotal'),
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: ValueBox(
            title: 'AI Larsen',
            value: patient.aiLarsenTotal == null
              ? '${patient.aiAssessedJointCount}/18'
              : '${patient.aiLarsenTotal}/90',
            subtitle: patient.aiLarsenGrade == null
              ? vm.tr('aiLarsenIncomplete')
              : 'Grade ${patient.aiLarsenGrade}',
            color: kAmber,
          )),
          const SizedBox(width: 10),
          Expanded(child: ValueBox(
            title: 'AI %',
            value: patient.aiLarsenPercent == null
              ? '—' : '${patient.aiLarsenPercent!.toStringAsFixed(1)}%',
            subtitle: vm.tr('aiProvisional'), color: kAmber,
          )),
        ]),
        const SizedBox(height: 15),
        Text(vm.tr('reviewedLarsenTotal'),
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: ValueBox(title: 'Larsen',
            value: total == null ? '$count/18' : '$total/90',
            subtitle: total == null ? vm.tr('larsenIncomplete') : 'Stage ${patient.larsenGrade}')),
          const SizedBox(width: 10),
          Expanded(child: ValueBox(title: 'Larsen %',
            value: patient.larsenPercent == null
              ? '—' : '${patient.larsenPercent!.toStringAsFixed(1)}%',
            subtitle: vm.tr('review'))),
        ]),
        const SizedBox(height: 10),
        InfoWarning(vm.tr('jointMappingNotice')),
        const SizedBox(height: 12),
        Text(vm.tr('aiJointFindings'),
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
        const SizedBox(height: 5),
        Text(hasSuggestions
            ? '${vm.tr('larsenSuggestion')}: $assessableCount/18'
            : vm.tr('aiNoJointFindings'),
          style: const TextStyle(fontSize: 11, color: kAmber)),
        const SizedBox(height: 10),
        ...List.generate(18, (index) {
          final finding = findingByIndex[index];
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF6F7F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${index + 1}. ${kResearchJoints[index]}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
              const SizedBox(height: 5),
              Text(finding == null
                ? vm.tr('aiNoJointFindings')
                : finding.score == null
                    ? 'AI: ${vm.tr('notVisible')}'
                    : 'AI: ${finding.score}/5',
                style: const TextStyle(fontSize: 11, color: kAmber,
                  fontWeight: FontWeight.w800)),
              if (finding != null && finding.observation.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(finding.observation,
                  style: const TextStyle(fontSize: 11, color: kMuted, height: 1.35)),
              ],
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: Text(vm.tr('larsenManual'),
                  style: const TextStyle(fontSize: 10, color: kMuted))),
                DropdownButtonHideUnderline(child: DropdownButton<int?>(
                  value: patient.larsenScores[index],
                  hint: Text(vm.tr('unrated'), style: const TextStyle(fontSize: 11)),
                  items: [
                    DropdownMenuItem<int?>(value: null, child: Text(vm.tr('unrated'))),
                    ...List.generate(6, (value) => DropdownMenuItem<int?>(
                      value: value, child: Text('$value'))),
                  ],
                  onChanged: (value) async {
                    try {
                      await vm.setLarsenScore(patient, index, value);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(vm.tr('saveFailed'))));
                      }
                    }
                  },
                )),
              ]),
            ]),
          );
        }),
        InfoWarning(vm.tr('aiProvisional')),
        const SizedBox(height: 7),
        InfoWarning(vm.tr('reviewedScores')),
      ]),
    ));
  }
}

class ResearchTreatmentCard extends StatelessWidget {
  final Patient patient;
  const ResearchTreatmentCard({super.key, required this.patient});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    final category = patient.researchRemodelingGroup;
    final infoKey = category == null
      ? null : category == 'low' ? 'protocolLow' :
        category == 'medium' ? 'protocolMedium' : 'protocolHigh';
    return AppCard(child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle(vm.tr('remodeling')),
        const SizedBox(height: 9),
        Text(category == null ? vm.tr('review') : vm.tr(category),
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900,
            color: category == 'high' ? kRed : category == 'medium' ? kAmber : kInk)),
        const SizedBox(height: 7),
        if (category == null)
          Text(vm.tr('noClassification'),
            style: const TextStyle(fontSize: 12, height: 1.5))
        else ...[
          const SizedBox(height: 6),
          Text(vm.tr('protocolTitle'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 7),
          Text(vm.tr(infoKey!), style: const TextStyle(fontSize: 12, height: 1.5)),
        ],
        const SizedBox(height: 12),
        InfoWarning(vm.tr('doctorOnly')),
      ]),
    ));
  }
}

// ------------------------- Analysis / chat ---------------------------------
class AnalysisPage extends StatelessWidget {
  const AnalysisPage({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    if (vm.patients.isEmpty) {
      return Scaffold(appBar: AppBar(title: Text(vm.tr('analysis'))),
        body: Center(child: Text(vm.tr('add'))));
    }
    final patient = vm.selectedPatient ?? vm.patients.first;
    return Scaffold(
      appBar: AppBar(title: Text(vm.tr('analysis'),
        style: const TextStyle(fontWeight: FontWeight.w900)),
        actions: const [LanguageMenu()]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 26), children: [
        DropdownButtonFormField<String>(
          value: patient.id,
          decoration: InputDecoration(labelText: vm.tr('patients')),
          isExpanded: true,
          items: vm.patients.map((p) => DropdownMenuItem(
            value: p.id, child: Text(p.fullName))).toList(),
          onChanged: (id) {
            if (id == null) return;
            vm.selectPatient(vm.patients.firstWhere((p) => p.id == id));
          },
        ),
        const SizedBox(height: 14),
        UnifiedAssessmentCard(key: ValueKey('assessment-${patient.id}'), patient: patient),
        const SizedBox(height: 13),
        LarsenEditor(patient: patient),
        const SizedBox(height: 13),
        ResearchTreatmentCard(patient: patient),
        const SizedBox(height: 13),
        FilledButton.icon(
          onPressed: vm.aiLoading ? null : () async {
            await vm.generateAiAnalysis(patient);
            if (!context.mounted) return;
            showModalBottomSheet(
              context: context, isScrollControlled: true,
              showDragHandle: true, builder: (_) => const AiResultSheet());
          },
          icon: vm.aiLoading
            ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.auto_awesome),
          label: Text(vm.tr('aiButton')),
          style: FilledButton.styleFrom(backgroundColor: kInk,
            minimumSize: const Size(double.infinity, 50)),
        ),
        const SizedBox(height: 16),
        AiAssistantPanel(patient: patient),
        const SizedBox(height: 18),
        SectionTitle(vm.tr('dynamics')),
        const SizedBox(height: 8),
        AppCard(child: SizedBox(height: 210, child: Padding(
          padding: const EdgeInsets.all(16),
          child: CustomPaint(
            painter: AnxaLinePainter(
              patient.records.reversed.map((r) => r.anxA1PgMl).toList()),
            child: const SizedBox.expand(),
          ),
        ))),
        const SizedBox(height: 6),
        const Text('ANXA1 · pg/mL', style: TextStyle(color: kMuted, fontSize: 11)),
        const SizedBox(height: 16),
        SectionTitle(vm.tr('history')),
        const SizedBox(height: 8),
        AppCard(child: Column(children: [
          for (final record in patient.records)
            ListTile(
              title: Text(formatDate(record.date), style: const TextStyle(fontSize: 12)),
              subtitle: Text('DAS28: ${record.das28.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 11)),
              trailing: Text('${record.anxA1PgMl.toStringAsFixed(0)} pg/mL',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
            ),
        ])),
      ]),
    );
  }
}

class AiAssistantPanel extends StatelessWidget {
  final Patient patient;
  const AiAssistantPanel({super.key, required this.patient});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    final messages = vm.chatFor(patient);
    final language = vm.language;
    String question(String type) {
      if (type == 'treatment') {
        return language == AppLanguage.ru
          ? 'Объясните исследовательский протокол, не назначая лечение.'
          : language == AppLanguage.en
            ? 'Explain the research protocol without prescribing treatment.'
            : 'Davolash tadqiqot protokolini dori buyurmasdan tushuntiring.';
      }
      if (type == 'risk') {
        return language == AppLanguage.ru
          ? 'Объясните DAS28, ANXA1 и ограничения оценки ремоделирования.'
          : language == AppLanguage.en
            ? 'Explain DAS28, ANXA1 and limitations of remodeling assessment.'
            : 'DAS28, ANXA1 va remodellanish bahosi cheklovlarini tushuntiring.';
      }
      return language == AppLanguage.ru
        ? 'Объясните показатели пациента в исследовательских целях.'
        : language == AppLanguage.en
          ? 'Explain this patient’s research indicators.'
          : 'Bemorning tadqiqot ko‘rsatkichlarini tushuntiring.';
    }
    return AppCard(child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.auto_awesome, color: kInk),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(vm.tr('aiAssistant'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            Text(vm.tr('aiContext'),
              style: const TextStyle(fontSize: 10, color: kMuted)),
          ])),
          IconButton(
            tooltip: vm.tr('clearChat'),
            onPressed: messages.isEmpty ? null : () => vm.clearAiChat(patient),
            icon: const Icon(Icons.delete_outline),
          ),
        ]),
        const SizedBox(height: 11),
        Wrap(spacing: 7, runSpacing: 7, children: [
          ActionChip(
            label: Text(vm.tr('quickAnalyze')),
            onPressed: vm.aiChatLoading ? null
              : () => vm.askAi(patient: patient, predefinedQuestion: question('analyze'))),
          ActionChip(
            label: Text(vm.tr('quickRisk')),
            onPressed: vm.aiChatLoading ? null
              : () => vm.askAi(patient: patient, predefinedQuestion: question('risk'))),
          ActionChip(
            label: Text(vm.tr('quickTreatment')),
            onPressed: vm.aiChatLoading ? null
              : () => vm.askAi(patient: patient, predefinedQuestion: question('treatment'))),
        ]),
        if (messages.isEmpty) ...[
          const SizedBox(height: 10),
          Text(vm.tr('aiEmpty'), style: const TextStyle(color: kMuted, fontSize: 12)),
        ] else ...[
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: ListView.separated(
              shrinkWrap: true, itemCount: messages.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final message = messages[index];
                return Align(
                  alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.70),
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: message.isUser ? kInk : kBackground,
                      borderRadius: BorderRadius.circular(13)),
                    child: SelectableText(message.text,
                      style: TextStyle(color: message.isUser ? Colors.white : kInk,
                        height: 1.5, fontSize: 12)),
                  ),
                );
              },
            ),
          ),
        ],
        if (vm.aiChatLoading) ...[
          const SizedBox(height: 9), const LinearProgressIndicator(minHeight: 3),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(
            controller: vm.aiQuestionController,
            enabled: !vm.aiChatLoading,
            minLines: 1, maxLines: 4,
            decoration: InputDecoration(hintText: vm.tr('askAi')),
          )),
          const SizedBox(width: 8),
          SizedBox(height: 50, width: 50, child: FilledButton(
            onPressed: vm.aiChatLoading ? null : () => vm.askAi(patient: patient),
            style: FilledButton.styleFrom(backgroundColor: kInk, padding: EdgeInsets.zero),
            child: const Icon(Icons.send_rounded),
          )),
        ]),
      ]),
    ));
  }
}

class AiResultSheet extends StatelessWidget {
  const AiResultSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    return SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      child: SingleChildScrollView(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(vm.tr('aiButton')),
          const SizedBox(height: 12),
          SelectableText(vm.aiResult.isEmpty ? vm.tr('aiError') : vm.aiResult,
            style: const TextStyle(fontSize: 13, height: 1.6)),
          const SizedBox(height: 16),
          InfoWarning(vm.tr('disclaimer')),
        ],
      )),
    ));
  }
}

class AnxaLinePainter extends CustomPainter {
  final List<double> values;
  AnxaLinePainter(this.values);
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = const Color(0xFFE5E8EC)..strokeWidth = 1;
    final line = Paint()..color = kInk..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
    for (int i = 0; i <= 4; i++) {
      final y = 12 + (size.height - 30) * i / 4;
      canvas.drawLine(Offset(22, y), Offset(size.width - 8, y), grid);
    }
    if (values.isEmpty) return;
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final scale = maxValue > 8000 ? maxValue * 1.1 : 8000.0;
    final left = 23.0;
    final right = size.width - 12;
    final bottom = size.height - 20;
    const top = 12.0;
    double x(int i) => values.length == 1
      ? (left + right) / 2 : left + (right - left) * i / (values.length - 1);
    double y(double value) => bottom - (bottom - top) * (value / scale).clamp(0.0, 1.0).toDouble();
    final path = Path();
    for (int i = 0; i < values.length; i++) {
      if (i == 0) { path.moveTo(x(i), y(values[i])); }
      else { path.lineTo(x(i), y(values[i])); }
    }
    canvas.drawPath(path, line);
    final dot = Paint()..color = kInk;
    for (int i = 0; i < values.length; i++) {
      canvas.drawCircle(Offset(x(i), y(values[i])), 4, dot);
    }
  }
  @override
  bool shouldRepaint(covariant AnxaLinePainter oldDelegate) {
    if (values.length != oldDelegate.values.length) return true;
    for (int i = 0; i < values.length; i++) {
      if (values[i] != oldDelegate.values[i]) return true;
    }
    return false;
  }
}

// ------------------------- New patient -------------------------------------
class AddPatientPage extends StatefulWidget {
  const AddPatientPage({super.key});
  @override
  State<AddPatientPage> createState() => _AddPatientPageState();
}

class _AddPatientPageState extends State<AddPatientPage> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final birth = TextEditingController();
  final phone = TextEditingController(text: '+998 ');
  final years = TextEditingController(text: '0');
  final months = TextEditingController(text: '0');
  final anx = TextEditingController();
  final das = TextEditingController();
  String gender = 'male';
  bool antiCcp = true;
  bool rf = true;
  bool erosions = false;
  final ImagePicker _xrayPicker = ImagePicker();
  String? _pickedRightXrayPath;
  String? _pickedLeftXrayPath;
  String? _xrayError;
  bool _saving = false;

  Future<void> pickPatientXray(bool rightHand) async {
    try {
      final selected = await _xrayPicker.pickImage(source: ImageSource.gallery);
      if (selected == null || mounted == false) return;
      final file = File(selected.path);
      if (await file.length() > 8 * 1024 * 1024) {
        if (mounted) setState(() => _xrayError =
          context.read<ArthroMindState>().tr('imageTooBig'));
        return;
      }
      final ext = selected.path.toLowerCase().split('.').last;
      if (['jpg', 'jpeg', 'png', 'webp'].contains(ext) == false) {
        if (mounted) setState(() => _xrayError = 'JPG / PNG / WEBP');
        return;
      }
      if (mounted) setState(() {
        if (rightHand) {
          _pickedRightXrayPath = selected.path;
        } else {
          _pickedLeftXrayPath = selected.path;
        }
        _xrayError = null;
      });
    } catch (error) {
      if (mounted) setState(() => _xrayError = error.toString());
    }
  }

  @override
  void dispose() {
    for (final controller in [name, birth, phone, years, months, anx, das]) {
      controller.dispose();
    }
    super.dispose();
  }

  double? asNumber(String? text) =>
      double.tryParse((text ?? '').trim().replaceAll(',', '.'));

  DateTime? asDate(String value) {
    final parts = value.trim().split('.');
    if (parts.length != 3) return null;
    final day = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final year = int.tryParse(parts[2]);
    if (day == null || month == null || year == null) return null;
    if (year < 1900 || month < 1 || month > 12 || day < 1 || day > 31) return null;
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day ||
        date.isAfter(DateTime.now())) return null;
    return date;
  }

  Future<void> chooseBirthDate() async {
    final today = DateTime.now();
    final selected = await showDatePicker(
      context: context, firstDate: DateTime(1900), lastDate: today,
      initialDate: DateTime(today.year - 35, today.month, today.day),
    );
    if (selected != null && mounted) birth.text = formatDate(selected);
  }

  Future<void> save() async {
    if (_saving) return;
    final vm = context.read<ArthroMindState>();
    if (formKey.currentState?.validate() != true) return;
    final rightPath = _pickedRightXrayPath;
    final leftPath = _pickedLeftXrayPath;
    if (rightPath == null || leftPath == null ||
        await File(rightPath).exists() == false ||
        await File(leftPath).exists() == false) {
      setState(() => _xrayError = vm.tr('bothXraysRequired'));
      return;
    }
    if (rightPath == leftPath) {
      setState(() => _xrayError = vm.tr('bothXraysRequired'));
      return;
    }
    final date = asDate(birth.text);
    if (date == null) return;
    setState(() => _saving = true);
    try {
      final patient = Patient(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        fullName: name.text.trim(), birthDate: date, gender: gender,
        phone: phone.text.trim(), diseaseYears: int.parse(years.text.trim()),
        diseaseMonths: int.parse(months.text.trim()),
        antiCcpPositive: antiCcp, rfPositive: rf, erosions: erosions,
        records: [LabRecord(
          date: DateTime.now(),
          anxA1PgMl: asNumber(anx.text)!, das28: asNumber(das.text)!,
        )],
      );
      await vm.registerPatient(patient, rightPath, leftPath);
      if (mounted == false) return;
      vm.setNav(3); // Analysis page with the saved patient's attached X-ray
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${vm.tr('saved')}. ${vm.tr('xraySaved')}')));
      formKey.currentState?.reset();
      for (final controller in [name, birth, anx, das]) controller.clear();
      years.text = '0';
      months.text = '0';
      phone.text = '+998 ';
      setState(() {
        gender = 'male'; antiCcp = true; rf = true; erosions = false;
        _pickedRightXrayPath = null;
        _pickedLeftXrayPath = null;
        _xrayError = null;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${vm.tr('saveFailed')} $error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    String? requiredText(String? text) => (text == null || text.trim().isEmpty)
      ? vm.tr('required') : null;
    String? numeric(String? text, {double max = 1000000}) {
      if (text == null || text.trim().isEmpty) return vm.tr('required');
      final value = asNumber(text);
      if (value == null || value.isNaN || value.isInfinite || value < 0 || value > max) {
        return vm.tr('number');
      }
      return null;
    }
    String? integerValidator(String? text, {required int max}) {
      if (text == null || text.trim().isEmpty) return vm.tr('required');
      final value = int.tryParse(text.trim());
      if (value == null || value < 0 || value > max) return vm.tr('badDuration');
      return null;
    }
    return Scaffold(
      appBar: AppBar(title: Text(vm.tr('add'),
        style: const TextStyle(fontWeight: FontWeight.w900)),
        actions: const [LanguageMenu()]),
      body: Form(
        key: formKey,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 26), children: [
          TextFormField(controller: name, validator: requiredText,
            decoration: InputDecoration(labelText: vm.tr('fullName'))),
          const SizedBox(height: 11),
          TextFormField(
            controller: birth, readOnly: true,
            onTap: chooseBirthDate,
            validator: (value) => asDate(value ?? '') == null ? vm.tr('badDate') : null,
            decoration: InputDecoration(labelText: vm.tr('birth'), hintText: 'DD.MM.YYYY',
              suffixIcon: const Icon(Icons.calendar_month_outlined)),
          ),
          const SizedBox(height: 11),
          SegmentedButton<String>(
            segments: [ButtonSegment(value: 'male', label: Text(vm.tr('male'))),
              ButtonSegment(value: 'female', label: Text(vm.tr('female')))],
            selected: {gender},
            onSelectionChanged: (value) => setState(() => gender = value.first),
          ),
          const SizedBox(height: 11),
          TextFormField(controller: phone, validator: requiredText,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: vm.tr('phone'))),
          const SizedBox(height: 19),
          SectionTitle(vm.tr('clinical')),
          const SizedBox(height: 9),
          Text(vm.tr('duration'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 9),
          Row(children: [
            Expanded(child: TextFormField(
              controller: years, validator: (s) => integerValidator(s, max: 120),
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: vm.tr('years')))),
            const SizedBox(width: 10),
            Expanded(child: TextFormField(
              controller: months, validator: (s) => integerValidator(s, max: 11),
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: vm.tr('months')))),
          ]),
          const SizedBox(height: 11),
          TextFormField(
            controller: anx, validator: numeric,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Anneksin A1 (pg/mL)'),
          ),
          const SizedBox(height: 11),
          TextFormField(
            controller: das, validator: (s) => numeric(s, max: 10),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'DAS28'),
          ),
          const SizedBox(height: 12),
          BooleanSelector(title: 'Anti-CCP', value: antiCcp,
            onChanged: (value) => setState(() => antiCcp = value),
            yes: vm.tr('positive'), no: vm.tr('negative')),
          const SizedBox(height: 10),
          BooleanSelector(title: 'RF', value: rf,
            onChanged: (value) => setState(() => rf = value),
            yes: vm.tr('positive'), no: vm.tr('negative')),
          const SizedBox(height: 10),
          BooleanSelector(title: vm.tr('erosions'), value: erosions,
            onChanged: (value) => setState(() => erosions = value),
            yes: vm.tr('yes'), no: vm.tr('no')),
          const SizedBox(height: 18),
          SectionTitle('${vm.tr('xray')} *'),
          const SizedBox(height: 8),
          Text(vm.tr('bilateralInfo'),
            style: const TextStyle(fontSize: 11, color: kMuted)),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: HandXrayPreview(
              title: vm.tr('rightXray'), path: _pickedRightXrayPath,
              busy: _saving, onTap: () => pickPatientXray(true),
            )),
            const SizedBox(width: 10),
            Expanded(child: HandXrayPreview(
              title: vm.tr('leftXray'), path: _pickedLeftXrayPath,
              busy: _saving, onTap: () => pickPatientXray(false),
            )),
          ]),
          const SizedBox(height: 5),

          if (_xrayError != null) ...[
            const SizedBox(height: 6),
            Text(_xrayError!, style: const TextStyle(color: kRed, fontSize: 12)),
          ],
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _saving ? null : save,
            style: FilledButton.styleFrom(minimumSize: const Size(double.infinity, 54),
              backgroundColor: kInk),
            child: _saving
                ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white)),
                    const SizedBox(width: 10),
                    Text(vm.tr('saving')),
                  ])
                : Text(vm.tr('save'), style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
          const SizedBox(height: 14),
          Text(vm.tr('storageLocal'), style: const TextStyle(color: kMuted, fontSize: 11)),
        ]),
      ),
    );
  }
}

class BooleanSelector extends StatelessWidget {
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String yes;
  final String no;
  const BooleanSelector({
    super.key, required this.title, required this.value,
    required this.onChanged, required this.yes, required this.no,
  });
  @override
  Widget build(BuildContext context) => Row(children: [
    Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
    SegmentedButton<bool>(
      segments: [ButtonSegment(value: true, label: Text(yes)),
        ButtonSegment(value: false, label: Text(no))],
      selected: {value},
      onSelectionChanged: (selection) => onChanged(selection.first),
    ),
  ]);
}

// ------------------------- Other imaging -----------------------------------
class VisualizationPage extends StatefulWidget {
  final Patient patient;
  const VisualizationPage({super.key, required this.patient});
  @override
  State<VisualizationPage> createState() => _VisualizationPageState();
}

class _VisualizationPageState extends State<VisualizationPage> {
  final ImagePicker picker = ImagePicker();
  int tab = 0;
  String? uploadError;

  Future<void> pickImage() async {
    try {
      final image = await picker.pickImage(source: ImageSource.gallery);
      if (image == null || mounted == false) return;
      final vm = context.read<ArthroMindState>();
      if (tab == 0 || tab == 1) {
        await vm.setHandXray(
          widget.patient, rightHand: tab == 0, path: image.path);
      } else {
        await vm.setOtherImage(widget.patient, tab, image.path);
      }
      if (mounted) setState(() => uploadError = null);
    } catch (error) {
      if (mounted) setState(() => uploadError = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    final patient = widget.patient;
    final path = tab == 0 ? patient.rightHandXrayPath
      : tab == 1 ? patient.leftHandXrayPath
      : tab == 2 ? patient.ultrasoundImagePath : patient.mriImagePath;
    final valid = path != null && File(path).existsSync();
    final analyzing = vm.isXrayAnalyzing(patient);
    return Scaffold(
      appBar: AppBar(title: Text(vm.tr('visualization'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SingleChildScrollView(scrollDirection: Axis.horizontal,
          child: SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, label: Text(vm.tr('rightXray'))),
              ButtonSegment(value: 1, label: Text(vm.tr('leftXray'))),
              ButtonSegment(value: 2, label: Text(vm.tr('uzi'))),
              ButtonSegment(value: 3, label: Text(vm.tr('mri'))),
            ],
            selected: {tab},
            onSelectionChanged: (value) => setState(() => tab = value.first),
          ),
        ),
        const SizedBox(height: 15),
        InkWell(
          onTap: analyzing ? null : pickImage,
          child: Container(
            height: 260, alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF18222D),
              borderRadius: BorderRadius.circular(16),
            ),
            child: valid
              ? Image.file(File(path!), height: 250,
                  width: double.infinity, fit: BoxFit.contain)
              : const Icon(Icons.add_photo_alternate_outlined,
                  size: 65, color: Colors.white),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: analyzing ? null : pickImage,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text(vm.tr('chooseImage')),
        ),
        if (uploadError != null)
          Text(uploadError!, style: const TextStyle(color: kRed, fontSize: 12)),
        if (tab == 0 || tab == 1) ...[
          const SizedBox(height: 10),
          InfoWarning(vm.tr('scoresReset')),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: analyzing || patient.rightHandXrayPath == null ||
                patient.leftHandXrayPath == null
                ? null : () => vm.analyzeXray(patient),
            icon: const Icon(Icons.auto_awesome),
            label: Text(analyzing ? vm.tr('analyzing') : vm.tr('analyzeXray')),
          )),
          if (patient.xrayAiAnalysis != null) ...[
            const SizedBox(height: 12),
            AppCard(child: Padding(padding: const EdgeInsets.all(15),
              child: SelectableText(patient.xrayAiAnalysis!,
                style: const TextStyle(fontSize: 12, height: 1.6)))),
          ],
        ],
        if (patient.xrayImagePath != null) ...[
          const SizedBox(height: 15),
          InfoWarning(vm.tr('legacyUnassigned')),
        ],
        const SizedBox(height: 14),
        InfoWarning(vm.tr('disclaimer')),
      ]),
    );
  }
}

// ------------------------- Profile -----------------------------------------
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ArthroMindState>();
    return Scaffold(
      appBar: AppBar(title: Text(vm.tr('profile'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const CircleAvatar(radius: 45,
          child: Icon(Icons.medical_services_outlined, size: 43, color: kInk)),
        const SizedBox(height: 12),
        Text(vm.tr('doctor'), textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
        const SizedBox(height: 23),
        AppCard(child: Column(children: [
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(vm.tr('language')),
            trailing: DropdownButtonHideUnderline(child: DropdownButton<AppLanguage>(
              value: vm.language,
              items: AppLanguage.values.map((lang) => DropdownMenuItem(
                value: lang, child: Text(lang.label))).toList(),
              onChanged: (lang) { if (lang != null) vm.setLanguage(lang); },
            )),
          ),
          const Divider(height: 1),
          ListTile(leading: const Icon(Icons.info_outline),
            title: Text(vm.tr('about')),
            subtitle: const Text('ArthroMind — research prototype')),
        ])),
        const SizedBox(height: 15),
        InfoWarning(vm.tr('disclaimer')),
        const SizedBox(height: 10),
        Text(vm.tr('notSaved'), textAlign: TextAlign.center,
          style: const TextStyle(color: kMuted, fontSize: 11)),
      ]),
    );
  }
}
