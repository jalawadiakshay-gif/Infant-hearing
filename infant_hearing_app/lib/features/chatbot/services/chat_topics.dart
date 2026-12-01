// What the assistant can say: baby hearing, baby health and hospital visits.
//
// Every reply the assistant gives is one of the texts in this file, so it can
// never answer outside this domain. Answers are short and in simple words, in
// English, Hindi, Kannada and Marathi. They follow WHO / national guidance
// (EHDI 1-3-6, IMNCI danger signs, the national immunisation schedule) and
// never give a diagnosis or a medicine dose.
//
// How questions are matched to topics is in chat_keywords.dart.

class ChatTopic {
  const ChatTopic({
    required this.id,
    required this.title,
    required this.answer,
    this.related = const [],
  });

  final String id;
  final Map<String, String> title;
  final Map<String, String> answer;
  final List<String> related;

  String titleIn(String lang) => title[lang] ?? title['en']!;
  String answerIn(String lang) => answer[lang] ?? answer['en']!;
}

/// Topic groups shown when the chat is empty and under "All topics"
/// (group titles are ARB keys).
const chatTopicGroups = <String, List<String>>{
  'chatGroupHearing': ['screening_why', 'screening_how', 'questionnaire', 'boa', 'oae', 'abr'],
  'chatGroupResults': ['result_pass', 'result_monitor', 'result_refer', 'hospital_visit', 'hearing_loss_help'],
  'chatGroupGrowth': ['milestones', 'warning_signs', 'risk_factors'],
  'chatGroupHealth': [
    'danger_signs', 'fever', 'cough_cold', 'diarrhoea', 'jaundice', 'ear_infection', 'ear_care', 'newborn_care',
    'feeding', 'vaccines', 'noise',
  ],
  'chatGroupApp': ['app_help'],
};

/// Replies that are not a topic.
const chatReplies = <String, Map<String, String>>{
  'greeting': {
    'en': 'Hello! I can answer questions about your baby\'s hearing and health. Choose a topic or type your question.',
    'hi': 'नमस्ते! मैं आपके बच्चे के सुनने और स्वास्थ्य से जुड़े सवालों के जवाब दे सकता हूँ। कोई विषय चुनें या अपना सवाल लिखें।',
    'kn': 'ನಮಸ್ಕಾರ! ನಿಮ್ಮ ಮಗುವಿನ ಶ್ರವಣ ಮತ್ತು ಆರೋಗ್ಯದ ಪ್ರಶ್ನೆಗಳಿಗೆ ನಾನು ಉತ್ತರಿಸಬಲ್ಲೆ. ಒಂದು ವಿಷಯ ಆರಿಸಿ ಅಥವಾ ನಿಮ್ಮ ಪ್ರಶ್ನೆ ಬರೆಯಿರಿ.',
    'mr': 'नमस्कार! तुमच्या बाळाच्या ऐकण्याबद्दल आणि आरोग्याबद्दलच्या प्रश्नांची उत्तरे मी देऊ शकतो. एखादा विषय निवडा किंवा तुमचा प्रश्न लिहा.',
  },
  'thanks': {
    'en': 'You\'re welcome! Ask me anything about your baby\'s hearing or health.',
    'hi': 'आपका स्वागत है! बच्चे के सुनने या स्वास्थ्य के बारे में कुछ भी पूछें।',
    'kn': 'ಸ್ವಾಗತ! ಮಗುವಿನ ಶ್ರವಣ ಅಥವಾ ಆರೋಗ್ಯದ ಬಗ್ಗೆ ಏನು ಬೇಕಾದರೂ ಕೇಳಿ.',
    'mr': 'स्वागत आहे! बाळाच्या ऐकण्याबद्दल किंवा आरोग्याबद्दल काहीही विचारा.',
  },
  'outOfScope': {
    'en': 'Sorry, I can only answer questions about babies\' hearing, health and hospital visits. Please ask about your baby.',
    'hi': 'माफ़ कीजिए, मैं केवल बच्चों के सुनने, स्वास्थ्य और अस्पताल जाने से जुड़े सवालों के जवाब दे सकता हूँ। कृपया अपने बच्चे के बारे में पूछें।',
    'kn': 'ಕ್ಷಮಿಸಿ, ನಾನು ಮಕ್ಕಳ ಶ್ರವಣ, ಆರೋಗ್ಯ ಮತ್ತು ಆಸ್ಪತ್ರೆ ಭೇಟಿಯ ಪ್ರಶ್ನೆಗಳಿಗೆ ಮಾತ್ರ ಉತ್ತರಿಸಬಲ್ಲೆ. ದಯವಿಟ್ಟು ನಿಮ್ಮ ಮಗುವಿನ ಬಗ್ಗೆ ಕೇಳಿ.',
    'mr': 'माफ करा, मी फक्त बाळांचे ऐकणे, आरोग्य आणि रुग्णालय भेटींबद्दलच्या प्रश्नांची उत्तरे देऊ शकतो. कृपया तुमच्या बाळाबद्दल विचारा.',
  },
  'unknown': {
    'en': 'I don\'t have an answer for that yet. Please ask your ASHA worker or a doctor. You can also choose a topic below.',
    'hi': 'मेरे पास अभी इसका जवाब नहीं है। कृपया अपनी आशा कार्यकर्ता या डॉक्टर से पूछें। आप नीचे कोई विषय भी चुन सकते हैं।',
    'kn': 'ಇದಕ್ಕೆ ಈಗ ನನ್ನ ಬಳಿ ಉತ್ತರವಿಲ್ಲ. ದಯವಿಟ್ಟು ನಿಮ್ಮ ಆಶಾ ಕಾರ್ಯಕರ್ತೆ ಅಥವಾ ವೈದ್ಯರನ್ನು ಕೇಳಿ. ಕೆಳಗಿನ ಒಂದು ವಿಷಯವನ್ನೂ ಆರಿಸಬಹುದು.',
    'mr': 'याचे उत्तर सध्या माझ्याकडे नाही. कृपया तुमच्या आशा कार्यकर्तीला किंवा डॉक्टरांना विचारा. तुम्ही खालील एखादा विषयही निवडू शकता.',
  },
};

const chatTopics = <ChatTopic>[
  // ── Urgent first, so danger signs always win ────────────────────────────────
  ChatTopic(
    id: 'danger_signs',
    title: {
      'en': 'Danger signs: go to hospital',
      'hi': 'खतरे के संकेत: अस्पताल जाएँ',
      'kn': 'ಅಪಾಯದ ಲಕ್ಷಣಗಳು: ಆಸ್ಪತ್ರೆಗೆ ಹೋಗಿ',
      'mr': 'धोक्याची लक्षणे: रुग्णालयात जा',
    },
    answer: {
      'en': 'Go to the nearest hospital NOW (call 108 for an ambulance) if the baby:\n• has fits,\n• is not feeding,\n• breathes fast, or the chest pulls in while breathing,\n• is very cold or very hot,\n• does not move or is very sleepy,\n• has yellow palms or soles.',
      'hi': 'अभी नज़दीकी अस्पताल जाएँ (एम्बुलेंस के लिए 108 पर कॉल करें) अगर बच्चा:\n• को दौरे पड़ रहे हों,\n• दूध नहीं पी रहा हो,\n• तेज़ साँस ले रहा हो या साँस लेते समय छाती अंदर धँसती हो,\n• बहुत ठंडा या बहुत गर्म हो,\n• हिल नहीं रहा हो या बहुत सुस्त हो,\n• की हथेलियाँ या तलवे पीले हों।',
      'kn': 'ಮಗು ಹೀಗಿದ್ದರೆ ಈಗಲೇ ಹತ್ತಿರದ ಆಸ್ಪತ್ರೆಗೆ ಹೋಗಿ (ಆಂಬ್ಯುಲೆನ್ಸ್‌ಗೆ 108 ಕರೆ ಮಾಡಿ):\n• ಸೆಳೆತ ಬರುತ್ತಿದ್ದರೆ,\n• ಹಾಲು ಕುಡಿಯುತ್ತಿಲ್ಲದಿದ್ದರೆ,\n• ವೇಗವಾಗಿ ಉಸಿರಾಡುತ್ತಿದ್ದರೆ ಅಥವಾ ಉಸಿರಾಡುವಾಗ ಎದೆ ಒಳಗೆ ಎಳೆಯುತ್ತಿದ್ದರೆ,\n• ತುಂಬಾ ತಣ್ಣಗೆ ಅಥವಾ ತುಂಬಾ ಬಿಸಿಯಾಗಿದ್ದರೆ,\n• ಚಲಿಸುತ್ತಿಲ್ಲದಿದ್ದರೆ ಅಥವಾ ತುಂಬಾ ಮಂಕಾಗಿದ್ದರೆ,\n• ಅಂಗೈ ಅಥವಾ ಅಂಗಾಲು ಹಳದಿಯಾಗಿದ್ದರೆ.',
      'mr': 'बाळ असे असेल तर आत्ताच जवळच्या रुग्णालयात जा (रुग्णवाहिकेसाठी 108 वर कॉल करा):\n• झटके येत असतील,\n• दूध पीत नसेल,\n• जलद श्वास घेत असेल किंवा श्वास घेताना छाती आत ओढली जात असेल,\n• खूप थंड किंवा खूप गरम असेल,\n• हालचाल करत नसेल किंवा खूप मलूल असेल,\n• तळहात किंवा तळपाय पिवळे असतील.',
    },
    related: ['fever', 'jaundice', 'cough_cold'],
  ),
  ChatTopic(
    id: 'fever',
    title: {'en': 'Fever in a baby', 'hi': 'बच्चे को बुखार', 'kn': 'ಮಗುವಿಗೆ ಜ್ವರ', 'mr': 'बाळाला ताप'},
    answer: {
      'en': 'Fever means a temperature of 38°C (100.4°F) or more.\n• Baby under 3 months with any fever: see a doctor the same day.\n• Go to the hospital NOW if the baby has fits, is very sleepy, will not feed, breathes fast, or has a rash.\n• Keep breastfeeding and dress the baby lightly. Give medicine only as the doctor says.',
      'hi': '38°C (100.4°F) या उससे ज़्यादा तापमान बुखार है।\n• 3 महीने से छोटे बच्चे को कैसा भी बुखार हो: उसी दिन डॉक्टर को दिखाएँ।\n• अभी अस्पताल जाएँ अगर बच्चे को दौरे पड़ें, बहुत सुस्त हो, दूध न पिए, तेज़ साँस ले, या दाने हों।\n• स्तनपान जारी रखें और हल्के कपड़े पहनाएँ। दवा केवल डॉक्टर के कहने पर दें।',
      'kn': '38°C (100.4°F) ಅಥವಾ ಹೆಚ್ಚು ತಾಪಮಾನ ಎಂದರೆ ಜ್ವರ.\n• 3 ತಿಂಗಳೊಳಗಿನ ಮಗುವಿಗೆ ಯಾವುದೇ ಜ್ವರ ಇದ್ದರೆ: ಅದೇ ದಿನ ವೈದ್ಯರನ್ನು ಕಾಣಿ.\n• ಮಗುವಿಗೆ ಸೆಳೆತ, ತುಂಬಾ ಮಂಕು, ಹಾಲು ಕುಡಿಯದಿರುವುದು, ವೇಗದ ಉಸಿರು ಅಥವಾ ದದ್ದು ಇದ್ದರೆ ಈಗಲೇ ಆಸ್ಪತ್ರೆಗೆ ಹೋಗಿ.\n• ಎದೆಹಾಲು ಮುಂದುವರಿಸಿ, ಹಗುರ ಬಟ್ಟೆ ಹಾಕಿ. ವೈದ್ಯರು ಹೇಳಿದರೆ ಮಾತ್ರ ಔಷಧ ಕೊಡಿ.',
      'mr': '38°C (100.4°F) किंवा जास्त तापमान म्हणजे ताप.\n• 3 महिन्यांपेक्षा लहान बाळाला कोणताही ताप असेल तर: त्याच दिवशी डॉक्टरांना दाखवा.\n• बाळाला झटके आले, खूप मलूल असेल, दूध पीत नसेल, जलद श्वास घेत असेल किंवा पुरळ असेल तर आत्ताच रुग्णालयात जा.\n• स्तनपान चालू ठेवा आणि हलके कपडे घाला. औषध फक्त डॉक्टरांनी सांगितले तरच द्या.',
    },
    related: ['danger_signs', 'ear_infection', 'vaccines'],
  ),
  ChatTopic(
    id: 'jaundice',
    title: {'en': 'Jaundice (yellow skin)', 'hi': 'पीलिया (पीली त्वचा)', 'kn': 'ಕಾಮಾಲೆ (ಹಳದಿ ಚರ್ಮ)', 'mr': 'कावीळ (पिवळी त्वचा)'},
    answer: {
      'en': 'Yellow skin or eyes is common in the first week.\nSee a doctor quickly if:\n• it starts in the first 24 hours,\n• the palms, soles or legs turn yellow,\n• the baby is very sleepy or not feeding.\nVery high jaundice can harm hearing, so these babies need a hearing test.',
      'hi': 'पहले हफ़्ते में त्वचा या आँखों का पीला होना आम है।\nजल्दी डॉक्टर को दिखाएँ अगर:\n• यह पहले 24 घंटों में शुरू हो,\n• हथेलियाँ, तलवे या पैर पीले हो जाएँ,\n• बच्चा बहुत सुस्त हो या दूध न पिए।\nबहुत ज़्यादा पीलिया सुनने को नुकसान पहुँचा सकता है, इसलिए ऐसे बच्चों की सुनने की जाँच ज़रूरी है।',
      'kn': 'ಮೊದಲ ವಾರದಲ್ಲಿ ಚರ್ಮ ಅಥವಾ ಕಣ್ಣು ಹಳದಿಯಾಗುವುದು ಸಾಮಾನ್ಯ.\nಹೀಗಿದ್ದರೆ ಬೇಗ ವೈದ್ಯರನ್ನು ಕಾಣಿ:\n• ಮೊದಲ 24 ಗಂಟೆಗಳಲ್ಲೇ ಶುರುವಾದರೆ,\n• ಅಂಗೈ, ಅಂಗಾಲು ಅಥವಾ ಕಾಲುಗಳು ಹಳದಿಯಾದರೆ,\n• ಮಗು ತುಂಬಾ ಮಂಕಾಗಿದ್ದರೆ ಅಥವಾ ಹಾಲು ಕುಡಿಯದಿದ್ದರೆ.\nತುಂಬಾ ಹೆಚ್ಚಿನ ಕಾಮಾಲೆ ಶ್ರವಣಕ್ಕೆ ಹಾನಿ ಮಾಡಬಹುದು, ಆದ್ದರಿಂದ ಅಂತಹ ಮಕ್ಕಳಿಗೆ ಶ್ರವಣ ಪರೀಕ್ಷೆ ಬೇಕು.',
      'mr': 'पहिल्या आठवड्यात त्वचा किंवा डोळे पिवळे होणे सामान्य आहे.\nलवकर डॉक्टरांना दाखवा जर:\n• ती पहिल्या 24 तासांत सुरू झाली,\n• तळहात, तळपाय किंवा पाय पिवळे झाले,\n• बाळ खूप मलूल असेल किंवा दूध पीत नसेल.\nखूप जास्त कावीळ ऐकण्याला इजा करू शकते, म्हणून अशा बाळांची श्रवण चाचणी गरजेची आहे.',
    },
    related: ['risk_factors', 'danger_signs', 'screening_why'],
  ),
  ChatTopic(
    id: 'ear_infection',
    title: {
      'en': 'Ear pain or discharge',
      'hi': 'कान में दर्द या पानी आना',
      'kn': 'ಕಿವಿ ನೋವು ಅಥವಾ ಸೋರಿಕೆ',
      'mr': 'कान दुखणे किंवा कानातून पाणी',
    },
    answer: {
      'en': 'Signs of an ear infection: pulling the ear, crying a lot, fever, or pus or fluid from the ear.\n• Show the baby to a doctor soon.\n• Do not put oil, drops or home remedies in the ear without a doctor.\n• Repeated ear infections can affect hearing, so get them treated.',
      'hi': 'कान के संक्रमण के संकेत: कान खींचना, बहुत रोना, बुखार, या कान से मवाद या पानी आना।\n• जल्दी डॉक्टर को दिखाएँ।\n• डॉक्टर की सलाह के बिना कान में तेल, दवा की बूँदें या घरेलू नुस्खे न डालें।\n• बार-बार होने वाला कान का संक्रमण सुनने पर असर डाल सकता है, इसलिए इलाज कराएँ।',
      'kn': 'ಕಿವಿ ಸೋಂಕಿನ ಲಕ್ಷಣಗಳು: ಕಿವಿ ಎಳೆಯುವುದು, ತುಂಬಾ ಅಳುವುದು, ಜ್ವರ, ಅಥವಾ ಕಿವಿಯಿಂದ ಕೀವು ಅಥವಾ ನೀರು.\n• ಬೇಗ ವೈದ್ಯರಿಗೆ ತೋರಿಸಿ.\n• ವೈದ್ಯರ ಸಲಹೆ ಇಲ್ಲದೆ ಕಿವಿಗೆ ಎಣ್ಣೆ, ಡ್ರಾಪ್ಸ್ ಅಥವಾ ಮನೆಮದ್ದು ಹಾಕಬೇಡಿ.\n• ಪದೇ ಪದೇ ಬರುವ ಕಿವಿ ಸೋಂಕು ಶ್ರವಣಕ್ಕೆ ತೊಂದರೆ ಮಾಡಬಹುದು, ಆದ್ದರಿಂದ ಚಿಕಿತ್ಸೆ ಮಾಡಿಸಿ.',
      'mr': 'कानाच्या संसर्गाची लक्षणे: कान ओढणे, खूप रडणे, ताप, किंवा कानातून पू किंवा पाणी येणे.\n• लवकर डॉक्टरांना दाखवा.\n• डॉक्टरांच्या सल्ल्याशिवाय कानात तेल, थेंब किंवा घरगुती उपाय घालू नका.\n• वारंवार होणारा कानाचा संसर्ग ऐकण्यावर परिणाम करू शकतो, म्हणून उपचार करा.',
    },
    related: ['ear_care', 'fever', 'warning_signs'],
  ),
  ChatTopic(
    id: 'cough_cold',
    title: {'en': 'Cough and cold', 'hi': 'खांसी और ज़ुकाम', 'kn': 'ಕೆಮ್ಮು ಮತ್ತು ನೆಗಡಿ', 'mr': 'खोकला आणि सर्दी'},
    answer: {
      'en': 'Most coughs and colds get better in a few days.\n• Keep breastfeeding often.\n• Clean the nose gently with a soft, clean cloth.\n• Do not give cough syrup or any medicine without a doctor.\n• Go to the hospital NOW if the baby breathes fast, the chest pulls in while breathing, the breathing is noisy, or the baby cannot feed.',
      'hi': 'ज़्यादातर खांसी-ज़ुकाम कुछ दिनों में ठीक हो जाते हैं।\n• बार-बार स्तनपान कराते रहें।\n• नाक को नरम, साफ़ कपड़े से धीरे से साफ़ करें।\n• डॉक्टर की सलाह के बिना खांसी की सिरप या कोई दवा न दें।\n• अभी अस्पताल जाएँ अगर बच्चा तेज़ साँस ले, साँस लेते समय छाती अंदर धँसे, साँस में आवाज़ हो, या दूध न पी पाए।',
      'kn': 'ಹೆಚ್ಚಿನ ಕೆಮ್ಮು ಮತ್ತು ನೆಗಡಿ ಕೆಲವು ದಿನಗಳಲ್ಲಿ ಗುಣವಾಗುತ್ತದೆ.\n• ಆಗಾಗ ಎದೆಹಾಲು ಕುಡಿಸುತ್ತಿರಿ.\n• ಮೂಗನ್ನು ಮೃದುವಾದ, ಸ್ವಚ್ಛ ಬಟ್ಟೆಯಿಂದ ನಿಧಾನವಾಗಿ ಒರೆಸಿ.\n• ವೈದ್ಯರ ಸಲಹೆ ಇಲ್ಲದೆ ಕೆಮ್ಮಿನ ಸಿರಪ್ ಅಥವಾ ಯಾವುದೇ ಔಷಧ ಕೊಡಬೇಡಿ.\n• ಮಗು ವೇಗವಾಗಿ ಉಸಿರಾಡಿದರೆ, ಉಸಿರಾಡುವಾಗ ಎದೆ ಒಳಗೆ ಎಳೆದರೆ, ಉಸಿರಿನಲ್ಲಿ ಶಬ್ದ ಬಂದರೆ ಅಥವಾ ಹಾಲು ಕುಡಿಯಲಾಗದಿದ್ದರೆ ಈಗಲೇ ಆಸ್ಪತ್ರೆಗೆ ಹೋಗಿ.',
      'mr': 'बहुतेक खोकला आणि सर्दी काही दिवसांत बरी होते.\n• वारंवार स्तनपान देत रहा.\n• नाक मऊ, स्वच्छ कापडाने हळूच पुसा.\n• डॉक्टरांच्या सल्ल्याशिवाय खोकल्याचे सिरप किंवा कोणतेही औषध देऊ नका.\n• बाळ जलद श्वास घेत असेल, श्वास घेताना छाती आत ओढली जात असेल, श्वासात आवाज येत असेल किंवा दूध पिऊ शकत नसेल तर आत्ताच रुग्णालयात जा.',
    },
    related: ['danger_signs', 'fever', 'ear_infection'],
  ),
  ChatTopic(
    id: 'diarrhoea',
    title: {'en': 'Loose motions (diarrhoea)', 'hi': 'दस्त', 'kn': 'ಭೇದಿ', 'mr': 'जुलाब'},
    answer: {
      'en': 'Loose, watery stools 3 or more times a day is diarrhoea.\n• Keep breastfeeding, and feed more often.\n• Give ORS after each loose stool, and zinc as the health worker advises.\n• A baby under 2 months with loose stools should see a doctor the same day.\n• Go to the hospital NOW if there is blood in the stool, the eyes look sunken, or the baby is very sleepy or cannot drink.',
      'hi': 'दिन में 3 या ज़्यादा बार पतला, पानी जैसा मल होना दस्त है।\n• स्तनपान जारी रखें और ज़्यादा बार पिलाएँ।\n• हर पतले मल के बाद ORS दें, और ज़िंक स्वास्थ्य कार्यकर्ता के बताए अनुसार दें।\n• 2 महीने से छोटे बच्चे को दस्त हों तो उसी दिन डॉक्टर को दिखाएँ।\n• अभी अस्पताल जाएँ अगर मल में खून हो, आँखें धँसी हों, या बच्चा बहुत सुस्त हो या पी न पा रहा हो।',
      'kn': 'ದಿನಕ್ಕೆ 3 ಅಥವಾ ಹೆಚ್ಚು ಬಾರಿ ನೀರಿನಂತಹ ಮಲ ಹೋಗುವುದು ಭೇದಿ.\n• ಎದೆಹಾಲು ಮುಂದುವರಿಸಿ, ಹೆಚ್ಚು ಬಾರಿ ಕುಡಿಸಿ.\n• ಪ್ರತಿ ಬಾರಿ ಭೇದಿಯಾದ ನಂತರ ORS ಕೊಡಿ, ಆರೋಗ್ಯ ಕಾರ್ಯಕರ್ತರು ಹೇಳಿದಂತೆ ಜಿಂಕ್ ಕೊಡಿ.\n• 2 ತಿಂಗಳೊಳಗಿನ ಮಗುವಿಗೆ ಭೇದಿಯಾದರೆ ಅದೇ ದಿನ ವೈದ್ಯರನ್ನು ಕಾಣಿ.\n• ಮಲದಲ್ಲಿ ರಕ್ತ ಇದ್ದರೆ, ಕಣ್ಣು ಗುಳಿಬಿದ್ದಿದ್ದರೆ, ಅಥವಾ ಮಗು ತುಂಬಾ ಮಂಕಾಗಿದ್ದರೆ ಅಥವಾ ಕುಡಿಯಲಾಗದಿದ್ದರೆ ಈಗಲೇ ಆಸ್ಪತ್ರೆಗೆ ಹೋಗಿ.',
      'mr': 'दिवसातून 3 किंवा जास्त वेळा पातळ, पाण्यासारखी शौच होणे म्हणजे जुलाब.\n• स्तनपान चालू ठेवा आणि जास्त वेळा पाजा.\n• प्रत्येक पातळ शौचानंतर ORS द्या, आणि झिंक आरोग्य कार्यकर्त्यांनी सांगितल्याप्रमाणे द्या.\n• 2 महिन्यांपेक्षा लहान बाळाला जुलाब झाल्यास त्याच दिवशी डॉक्टरांना दाखवा.\n• शौचात रक्त असेल, डोळे खोल गेले असतील, किंवा बाळ खूप मलूल असेल किंवा पिऊ शकत नसेल तर आत्ताच रुग्णालयात जा.',
    },
    related: ['danger_signs', 'feeding', 'fever'],
  ),

  // ── Hearing checks ──────────────────────────────────────────────────────────
  ChatTopic(
    id: 'screening_why',
    title: {
      'en': 'Why check hearing early?',
      'hi': 'जल्दी सुनने की जाँच क्यों?',
      'kn': 'ಶ್ರವಣ ತಪಾಸಣೆ ಬೇಗ ಏಕೆ?',
      'mr': 'लवकर श्रवण तपासणी का?',
    },
    answer: {
      'en': 'Babies learn to talk by listening.\n• A few babies in every 1,000 are born with a hearing problem, and you cannot see it.\n• If it is found early, the baby can get help and learn to talk well.\n• The goal: check by 1 month, hospital test by 3 months (if needed), help by 6 months.',
      'hi': 'बच्चे सुनकर बोलना सीखते हैं।\n• हर 1,000 में से कुछ बच्चे सुनने की समस्या के साथ पैदा होते हैं, और यह दिखती नहीं है।\n• जल्दी पता चलने पर बच्चे को मदद मिलती है और वह अच्छी तरह बोलना सीख सकता है।\n• लक्ष्य: 1 महीने तक जाँच, ज़रूरत हो तो 3 महीने तक अस्पताल में जाँच, 6 महीने तक मदद।',
      'kn': 'ಮಕ್ಕಳು ಕೇಳುತ್ತಾ ಮಾತನಾಡಲು ಕಲಿಯುತ್ತಾರೆ.\n• ಪ್ರತಿ 1,000 ಮಕ್ಕಳಲ್ಲಿ ಕೆಲವು ಮಕ್ಕಳು ಶ್ರವಣ ಸಮಸ್ಯೆಯೊಂದಿಗೆ ಹುಟ್ಟುತ್ತಾರೆ, ಅದು ಕಣ್ಣಿಗೆ ಕಾಣುವುದಿಲ್ಲ.\n• ಬೇಗ ಗೊತ್ತಾದರೆ ಮಗುವಿಗೆ ಸಹಾಯ ಸಿಗುತ್ತದೆ ಮತ್ತು ಚೆನ್ನಾಗಿ ಮಾತನಾಡಲು ಕಲಿಯಬಹುದು.\n• ಗುರಿ: 1 ತಿಂಗಳೊಳಗೆ ತಪಾಸಣೆ, ಅಗತ್ಯವಿದ್ದರೆ 3 ತಿಂಗಳೊಳಗೆ ಆಸ್ಪತ್ರೆ ಪರೀಕ್ಷೆ, 6 ತಿಂಗಳೊಳಗೆ ಸಹಾಯ.',
      'mr': 'बाळे ऐकून बोलायला शिकतात.\n• दर 1,000 पैकी काही बाळे ऐकण्याच्या समस्येसह जन्माला येतात, आणि ती दिसत नाही.\n• लवकर कळले तर बाळाला मदत मिळते आणि ते चांगले बोलायला शिकू शकते.\n• ध्येय: 1 महिन्यापर्यंत तपासणी, गरज असल्यास 3 महिन्यांपर्यंत रुग्णालयात चाचणी, 6 महिन्यांपर्यंत मदत.',
    },
    related: ['screening_how', 'milestones', 'risk_factors'],
  ),
  ChatTopic(
    id: 'screening_how',
    title: {
      'en': 'How does the hearing check work?',
      'hi': 'सुनने की जाँच कैसे होती है?',
      'kn': 'ಶ್ರವಣ ತಪಾಸಣೆ ಹೇಗೆ ನಡೆಯುತ್ತದೆ?',
      'mr': 'श्रवण तपासणी कशी होते?',
    },
    answer: {
      'en': 'In this app the check has two steps:\n1. Questionnaire: about 10 minutes of simple questions about your baby.\n2. BOA hearing test: only if needed. The baby hears test sounds and we watch how the baby reacts.\nYou get the result (Pass, Monitor or Refer) and the next step right away. It does not hurt, and it works without internet.',
      'hi': 'इस ऐप में जाँच के दो चरण हैं:\n1. प्रश्नावली: बच्चे के बारे में लगभग 10 मिनट के आसान सवाल।\n2. BOA सुनने की जाँच: केवल ज़रूरत होने पर। बच्चे को जाँच की आवाज़ें सुनाई जाती हैं और देखा जाता है कि वह कैसी प्रतिक्रिया देता है।\nआपको तुरंत परिणाम (Pass, Monitor या Refer) और अगला कदम मिलता है। इसमें दर्द नहीं होता, और यह बिना इंटरनेट के भी चलता है।',
      'kn': 'ಈ ಆ್ಯಪ್‌ನಲ್ಲಿ ತಪಾಸಣೆಗೆ ಎರಡು ಹಂತಗಳಿವೆ:\n1. ಪ್ರಶ್ನಾವಳಿ: ಮಗುವಿನ ಬಗ್ಗೆ ಸುಮಾರು 10 ನಿಮಿಷದ ಸರಳ ಪ್ರಶ್ನೆಗಳು.\n2. BOA ಶ್ರವಣ ಪರೀಕ್ಷೆ: ಅಗತ್ಯವಿದ್ದರೆ ಮಾತ್ರ. ಮಗುವಿಗೆ ಪರೀಕ್ಷಾ ಶಬ್ದಗಳನ್ನು ಕೇಳಿಸಿ, ಮಗು ಹೇಗೆ ಪ್ರತಿಕ್ರಿಯಿಸುತ್ತದೆ ಎಂದು ನೋಡಲಾಗುತ್ತದೆ.\nಫಲಿತಾಂಶ (Pass, Monitor ಅಥವಾ Refer) ಮತ್ತು ಮುಂದಿನ ಹಂತ ತಕ್ಷಣ ಸಿಗುತ್ತದೆ. ಇದರಿಂದ ನೋವಾಗುವುದಿಲ್ಲ, ಮತ್ತು ಇದು ಇಂಟರ್ನೆಟ್ ಇಲ್ಲದೆಯೂ ಕೆಲಸ ಮಾಡುತ್ತದೆ.',
      'mr': 'या अॅपमध्ये तपासणीचे दोन टप्पे आहेत:\n1. प्रश्नावली: बाळाबद्दल सुमारे 10 मिनिटांचे सोपे प्रश्न.\n2. BOA श्रवण चाचणी: गरज असेल तरच. बाळाला चाचणीचे आवाज ऐकवले जातात आणि बाळ कसा प्रतिसाद देते ते पाहिले जाते.\nतुम्हाला लगेच निकाल (Pass, Monitor किंवा Refer) आणि पुढची पायरी मिळते. यात दुखत नाही, आणि हे इंटरनेटशिवायही चालते.',
    },
    related: ['questionnaire', 'boa', 'result_refer'],
  ),
  ChatTopic(
    id: 'questionnaire',
    title: {'en': 'The questionnaire', 'hi': 'प्रश्नावली', 'kn': 'ಪ್ರಶ್ನಾವಳಿ', 'mr': 'प्रश्नावली'},
    answer: {
      'en': 'The questionnaire has simple Yes / No questions about:\n• the baby\'s birth and health,\n• how the baby reacts to sounds,\n• your own worries.\nEvery question counts the same. Answer what you have seen; if you are not sure, choose the answer closest to what you usually see, or ask your ASHA worker. It takes about 10 minutes.',
      'hi': 'प्रश्नावली में हाँ / नहीं वाले आसान सवाल हैं:\n• बच्चे के जन्म और स्वास्थ्य के बारे में,\n• बच्चा आवाज़ों पर कैसी प्रतिक्रिया देता है,\n• आपकी अपनी चिंताएँ।\nहर सवाल का महत्व बराबर है। जो आपने देखा है वही बताएँ; पक्का न हो तो वह उत्तर चुनें जो आप ज़्यादातर देखते हैं, या अपनी आशा कार्यकर्ता से पूछें। इसमें लगभग 10 मिनट लगते हैं।',
      'kn': 'ಪ್ರಶ್ನಾವಳಿಯಲ್ಲಿ ಹೌದು / ಇಲ್ಲ ಎಂಬ ಸರಳ ಪ್ರಶ್ನೆಗಳಿವೆ:\n• ಮಗುವಿನ ಜನನ ಮತ್ತು ಆರೋಗ್ಯದ ಬಗ್ಗೆ,\n• ಮಗು ಶಬ್ದಗಳಿಗೆ ಹೇಗೆ ಪ್ರತಿಕ್ರಿಯಿಸುತ್ತದೆ,\n• ನಿಮ್ಮ ಸ್ವಂತ ಚಿಂತೆಗಳು.\nಪ್ರತಿ ಪ್ರಶ್ನೆಗೂ ಸಮಾನ ಮಹತ್ವ. ನೀವು ನೋಡಿದ್ದನ್ನೇ ಹೇಳಿ; ಖಚಿತವಿಲ್ಲದಿದ್ದರೆ ನೀವು ಹೆಚ್ಚಾಗಿ ನೋಡುವುದಕ್ಕೆ ಹತ್ತಿರವಿರುವ ಉತ್ತರ ಆರಿಸಿ, ಅಥವಾ ನಿಮ್ಮ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಯನ್ನು ಕೇಳಿ. ಇದಕ್ಕೆ ಸುಮಾರು 10 ನಿಮಿಷ ಬೇಕು.',
      'mr': 'प्रश्नावलीत होय / नाही असे सोपे प्रश्न आहेत:\n• बाळाचा जन्म आणि आरोग्य,\n• बाळ आवाजाला कसा प्रतिसाद देते,\n• तुमच्या स्वतःच्या काळज्या.\nप्रत्येक प्रश्नाचे महत्त्व सारखे आहे. तुम्ही जे पाहिले तेच सांगा; खात्री नसेल तर तुम्ही बहुतेक वेळा जे पाहता त्याच्या सर्वात जवळचे उत्तर निवडा, किंवा तुमच्या आशा सेविकेला विचारा. यासाठी सुमारे 10 मिनिटे लागतात.',
    },
    related: ['screening_how', 'result_monitor', 'boa'],
  ),
  ChatTopic(
    id: 'boa',
    title: {'en': 'BOA hearing test', 'hi': 'BOA सुनने की जाँच', 'kn': 'BOA ಶ್ರವಣ ಪರೀಕ್ಷೆ', 'mr': 'BOA श्रवण चाचणी'},
    answer: {
      'en': 'BOA means watching how a baby reacts to sound.\n• Keep the baby calm, lying or sitting, in a quiet room.\n• The phone plays 3-second test sounds: a tone, and a "ba ba ba" voice if the baby does not react to the tone.\n• The camera checks for reactions like a startle, an eye blink or stopping movement, while the sound plays. You press 70, 45 or 90 dB for each sound and can correct any answer.\n• With your permission the phone camera records the test so a doctor can check it later.',
      'hi': 'BOA का मतलब है यह देखना कि बच्चा आवाज़ पर कैसी प्रतिक्रिया देता है।\n• बच्चे को शांत कमरे में, लिटाकर या बिठाकर रखें।\n• फ़ोन 3 सेकंड की जाँच की आवाज़ें बजाता है: एक टोन, और अगर बच्चा टोन पर प्रतिक्रिया न दे तो "बा बा बा" वाली आवाज़।\n• कैमरा चौंकना, पलक झपकाना या हिलना रुकना जैसी प्रतिक्रियाएँ देखता है जबकि आवाज़ बजती है। हर आवाज़ के लिए आप 70, 45 या 90 dB दबाते हैं और कोई भी उत्तर सुधार सकते हैं।\n• आपकी अनुमति से फ़ोन का कैमरा जाँच रिकॉर्ड करता है ताकि डॉक्टर बाद में देख सकें।',
      'kn': 'BOA ಎಂದರೆ ಮಗು ಶಬ್ದಕ್ಕೆ ಹೇಗೆ ಪ್ರತಿಕ್ರಿಯಿಸುತ್ತದೆ ಎಂದು ನೋಡುವುದು.\n• ಮಗುವನ್ನು ಶಾಂತ ಕೋಣೆಯಲ್ಲಿ ಮಲಗಿಸಿ ಅಥವಾ ಕೂರಿಸಿ.\n• ಫೋನ್ 3 ಸೆಕೆಂಡಿನ ಪರೀಕ್ಷಾ ಶಬ್ದಗಳನ್ನು ಕೇಳಿಸುತ್ತದೆ: ಒಂದು ಟೋನ್, ಮತ್ತು ಮಗು ಟೋನ್ ಶಬ್ದಕ್ಕೆ ಪ್ರತಿಕ್ರಿಯಿಸದಿದ್ದರೆ "ಬಾ ಬಾ ಬಾ" ಧ್ವನಿ.\n• ಕ್ಯಾಮೆರಾ ಬೆಚ್ಚುವುದು, ಕಣ್ಣು ಮಿಟುಕಿಸುವುದು ಅಥವಾ ಚಲನೆ ನಿಲ್ಲುವುದನ್ನು ಗಮನಿಸುತ್ತದೆ ಶಬ್ದ ಕೇಳಿಸುವಾಗಲೇ. ಪ್ರತಿ ಶಬ್ದಕ್ಕೆ ನೀವು 70, 45 ಅಥವಾ 90 dB ಒತ್ತುತ್ತೀರಿ ಮತ್ತು ಯಾವುದೇ ಉತ್ತರವನ್ನು ಸರಿಪಡಿಸಬಹುದು.\n• ನಿಮ್ಮ ಅನುಮತಿಯೊಂದಿಗೆ ಫೋನ್ ಕ್ಯಾಮೆರಾ ಪರೀಕ್ಷೆಯನ್ನು ರೆಕಾರ್ಡ್ ಮಾಡುತ್ತದೆ, ವೈದ್ಯರು ನಂತರ ನೋಡಬಹುದು.',
      'mr': 'BOA म्हणजे बाळ आवाजाला कसा प्रतिसाद देते ते पाहणे.\n• बाळाला शांत खोलीत झोपवून किंवा बसवून ठेवा.\n• फोन 3 सेकंदांचे चाचणीचे आवाज वाजवतो: एक टोन, आणि बाळाने टोनला प्रतिसाद न दिल्यास "बा बा बा" असा आवाज.\n• कॅमेरा दचकणे, डोळे मिचकावणे किंवा हालचाल थांबणे असे प्रतिसाद पाहतो आवाज वाजत असतानाच. प्रत्येक आवाजासाठी तुम्ही 70, 45 किंवा 90 dB दाबता आणि कोणतेही उत्तर दुरुस्त करू शकता.\n• तुमच्या परवानगीने फोनचा कॅमेरा चाचणी रेकॉर्ड करतो, म्हणजे डॉक्टर नंतर पाहू शकतात.',
    },
    related: ['screening_how', 'oae', 'result_refer'],
  ),
  ChatTopic(
    id: 'oae',
    title: {'en': 'OAE test (at hospital)', 'hi': 'OAE जाँच (अस्पताल में)', 'kn': 'OAE ಪರೀಕ್ಷೆ (ಆಸ್ಪತ್ರೆಯಲ್ಲಿ)', 'mr': 'OAE चाचणी (रुग्णालयात)'},
    answer: {
      'en': 'OAE is a quick hearing test done at the hospital.\n• A small soft tip is placed in the baby\'s ear.\n• It checks if the inner ear answers to sound.\n• It does not hurt and takes a few minutes. It works best while the baby sleeps.',
      'hi': 'OAE अस्पताल में होने वाली सुनने की एक छोटी जाँच है।\n• बच्चे के कान में एक छोटा नरम सिरा रखा जाता है।\n• यह देखता है कि अंदर का कान आवाज़ का जवाब देता है या नहीं।\n• इसमें दर्द नहीं होता और कुछ ही मिनट लगते हैं। बच्चा सो रहा हो तो सबसे अच्छा।',
      'kn': 'OAE ಆಸ್ಪತ್ರೆಯಲ್ಲಿ ಮಾಡುವ ಬೇಗನೆ ಮುಗಿಯುವ ಶ್ರವಣ ಪರೀಕ್ಷೆ.\n• ಮಗುವಿನ ಕಿವಿಯಲ್ಲಿ ಸಣ್ಣ ಮೃದುವಾದ ತುದಿ ಇಡಲಾಗುತ್ತದೆ.\n• ಒಳಕಿವಿ ಶಬ್ದಕ್ಕೆ ಉತ್ತರಿಸುತ್ತದೆಯೇ ಎಂದು ಇದು ನೋಡುತ್ತದೆ.\n• ನೋವಾಗುವುದಿಲ್ಲ, ಕೆಲವೇ ನಿಮಿಷ ಸಾಕು. ಮಗು ನಿದ್ದೆಯಲ್ಲಿದ್ದರೆ ಉತ್ತಮ.',
      'mr': 'OAE ही रुग्णालयात होणारी झटपट श्रवण चाचणी आहे.\n• बाळाच्या कानात एक लहान मऊ टोक ठेवले जाते.\n• आतला कान आवाजाला उत्तर देतो का ते यातून कळते.\n• दुखत नाही आणि काही मिनिटेच लागतात. बाळ झोपलेले असेल तर उत्तम.',
    },
    related: ['abr', 'result_refer', 'hospital_visit'],
  ),
  ChatTopic(
    id: 'abr',
    title: {'en': 'ABR test (at hospital)', 'hi': 'ABR जाँच (अस्पताल में)', 'kn': 'ABR ಪರೀಕ್ಷೆ (ಆಸ್ಪತ್ರೆಯಲ್ಲಿ)', 'mr': 'ABR चाचणी (रुग्णालयात)'},
    answer: {
      'en': 'ABR checks the hearing nerve.\n• Small stickers are put on the baby\'s head and soft earphones play sounds.\n• The baby must sleep. It does not hurt.\n• It shows how well each ear hears. Doctors use it to confirm hearing loss.',
      'hi': 'ABR सुनने की नस की जाँच करता है।\n• बच्चे के सिर पर छोटे स्टिकर लगाए जाते हैं और नरम ईयरफ़ोन से आवाज़ें सुनाई जाती हैं।\n• बच्चे का सोना ज़रूरी है। इसमें दर्द नहीं होता।\n• इससे पता चलता है कि हर कान कितना अच्छा सुनता है। डॉक्टर इससे सुनने की कमी की पुष्टि करते हैं।',
      'kn': 'ABR ಶ್ರವಣ ನರವನ್ನು ಪರೀಕ್ಷಿಸುತ್ತದೆ.\n• ಮಗುವಿನ ತಲೆಗೆ ಸಣ್ಣ ಸ್ಟಿಕ್ಕರ್‌ಗಳನ್ನು ಹಾಕಿ, ಮೃದುವಾದ ಇಯರ್‌ಫೋನ್‌ನಿಂದ ಶಬ್ದ ಕೇಳಿಸಲಾಗುತ್ತದೆ.\n• ಮಗು ನಿದ್ದೆ ಮಾಡಬೇಕು. ನೋವಾಗುವುದಿಲ್ಲ.\n• ಪ್ರತಿ ಕಿವಿ ಎಷ್ಟು ಚೆನ್ನಾಗಿ ಕೇಳುತ್ತದೆ ಎಂದು ತೋರಿಸುತ್ತದೆ. ಶ್ರವಣ ದೋಷವನ್ನು ವೈದ್ಯರು ಇದರಿಂದ ಖಚಿತಪಡಿಸುತ್ತಾರೆ.',
      'mr': 'ABR श्रवणाच्या मज्जातंतूची चाचणी करते.\n• बाळाच्या डोक्यावर लहान स्टिकर लावले जातात आणि मऊ इअरफोनने आवाज ऐकवले जातात.\n• बाळ झोपलेले असणे गरजेचे आहे. दुखत नाही.\n• प्रत्येक कान किती चांगले ऐकतो ते यातून कळते. डॉक्टर यावरून श्रवणदोषाची खात्री करतात.',
    },
    related: ['oae', 'hearing_loss_help', 'hospital_visit'],
  ),

  // ── Results ─────────────────────────────────────────────────────────────────
  ChatTopic(
    id: 'result_pass',
    title: {'en': 'Result: Pass', 'hi': 'परिणाम: Pass', 'kn': 'ಫಲಿತಾಂಶ: Pass', 'mr': 'निकाल: Pass'},
    answer: {
      'en': 'Pass means your baby responded well in this check.\n• Keep watching the hearing milestones as your baby grows.\n• Some hearing problems start later. If you ever feel your baby does not hear well, check again or see a doctor.',
      'hi': 'Pass का मतलब है कि इस जाँच में बच्चे ने अच्छी प्रतिक्रिया दी।\n• बच्चे के बड़े होने के साथ सुनने के पड़ाव देखते रहें।\n• कुछ सुनने की समस्याएँ बाद में शुरू होती हैं। अगर कभी लगे कि बच्चा ठीक से नहीं सुनता, तो फिर से जाँच करें या डॉक्टर को दिखाएँ।',
      'kn': 'Pass ಎಂದರೆ ಈ ತಪಾಸಣೆಯಲ್ಲಿ ಮಗು ಚೆನ್ನಾಗಿ ಪ್ರತಿಕ್ರಿಯಿಸಿದೆ.\n• ಮಗು ಬೆಳೆದಂತೆ ಶ್ರವಣ ಹಂತಗಳನ್ನು ಗಮನಿಸುತ್ತಿರಿ.\n• ಕೆಲವು ಶ್ರವಣ ಸಮಸ್ಯೆಗಳು ನಂತರ ಶುರುವಾಗುತ್ತವೆ. ಮಗು ಸರಿಯಾಗಿ ಕೇಳುತ್ತಿಲ್ಲ ಎನಿಸಿದರೆ ಮತ್ತೆ ತಪಾಸಣೆ ಮಾಡಿ ಅಥವಾ ವೈದ್ಯರನ್ನು ಕಾಣಿ.',
      'mr': 'Pass म्हणजे या तपासणीत बाळाने चांगला प्रतिसाद दिला.\n• बाळ मोठे होताना श्रवण टप्पे पाहत रहा.\n• काही श्रवण समस्या नंतर सुरू होतात. बाळ नीट ऐकत नाही असे कधी वाटले तर पुन्हा तपासणी करा किंवा डॉक्टरांना दाखवा.',
    },
    related: ['milestones', 'warning_signs', 'risk_factors'],
  ),
  ChatTopic(
    id: 'result_monitor',
    title: {'en': 'Result: Monitor', 'hi': 'परिणाम: Monitor', 'kn': 'ಫಲಿತಾಂಶ: Monitor', 'mr': 'निकाल: Monitor'},
    answer: {
      'en': 'Monitor means some answers need a second look. It does not mean hearing loss.\n• Repeat the check in about 1 month. The app will remind you.\n• Meanwhile, talk and sing to your baby and watch how the baby reacts to sounds.',
      'hi': 'Monitor का मतलब है कि कुछ उत्तरों को दोबारा देखना है। इसका मतलब सुनने की कमी नहीं है।\n• लगभग 1 महीने बाद जाँच दोबारा करें। ऐप आपको याद दिलाएगा।\n• तब तक बच्चे से बात करें, गाना गाएँ और देखें कि वह आवाज़ों पर कैसी प्रतिक्रिया देता है।',
      'kn': 'Monitor ಎಂದರೆ ಕೆಲವು ಉತ್ತರಗಳನ್ನು ಮತ್ತೆ ನೋಡಬೇಕು. ಇದು ಶ್ರವಣ ದೋಷ ಎಂದಲ್ಲ.\n• ಸುಮಾರು 1 ತಿಂಗಳ ನಂತರ ತಪಾಸಣೆ ಮತ್ತೆ ಮಾಡಿ. ಆ್ಯಪ್ ನಿಮಗೆ ನೆನಪಿಸುತ್ತದೆ.\n• ಅಲ್ಲಿಯವರೆಗೆ ಮಗುವಿನ ಜೊತೆ ಮಾತನಾಡಿ, ಹಾಡಿ, ಶಬ್ದಗಳಿಗೆ ಹೇಗೆ ಪ್ರತಿಕ್ರಿಯಿಸುತ್ತದೆ ಎಂದು ಗಮನಿಸಿ.',
      'mr': 'Monitor म्हणजे काही उत्तरे पुन्हा पाहायला हवीत. याचा अर्थ श्रवणदोष असा नाही.\n• सुमारे 1 महिन्याने तपासणी पुन्हा करा. अॅप तुम्हाला आठवण करून देईल.\n• तोपर्यंत बाळाशी बोला, गाणी म्हणा आणि ते आवाजाला कसा प्रतिसाद देते ते पाहा.',
    },
    related: ['milestones', 'questionnaire', 'warning_signs'],
  ),
  ChatTopic(
    id: 'result_refer',
    title: {'en': 'Result: Refer', 'hi': 'परिणाम: Refer', 'kn': 'ಫಲಿತಾಂಶ: Refer', 'mr': 'निकाल: Refer'},
    answer: {
      'en': 'Refer means your baby needs a proper hearing test at the hospital (OAE or ABR).\n• It does NOT mean your baby is deaf. Many babies who are referred hear normally.\n• Go soon: the test should be done before 3 months of age.\n• Take the referral slip and the baby\'s card with you.',
      'hi': 'Refer का मतलब है कि बच्चे की अस्पताल में ठीक से सुनने की जाँच (OAE या ABR) होनी चाहिए।\n• इसका मतलब यह नहीं कि बच्चा बहरा है। Refer होने वाले कई बच्चे सामान्य रूप से सुनते हैं।\n• जल्दी जाएँ: जाँच 3 महीने की उम्र से पहले हो जानी चाहिए।\n• रेफ़रल पर्ची और बच्चे का कार्ड साथ ले जाएँ।',
      'kn': 'Refer ಎಂದರೆ ಮಗುವಿಗೆ ಆಸ್ಪತ್ರೆಯಲ್ಲಿ ಸರಿಯಾದ ಶ್ರವಣ ಪರೀಕ್ಷೆ (OAE ಅಥವಾ ABR) ಬೇಕು.\n• ಮಗು ಕಿವುಡ ಎಂದು ಇದರ ಅರ್ಥವಲ್ಲ. Refer ಆದ ಹಲವು ಮಕ್ಕಳು ಸಾಮಾನ್ಯವಾಗಿ ಕೇಳುತ್ತಾರೆ.\n• ಬೇಗ ಹೋಗಿ: ಪರೀಕ್ಷೆ 3 ತಿಂಗಳ ವಯಸ್ಸಿನ ಮೊದಲು ಆಗಬೇಕು.\n• ಉಲ್ಲೇಖ ಚೀಟಿ ಮತ್ತು ಮಗುವಿನ ಕಾರ್ಡ್ ತೆಗೆದುಕೊಂಡು ಹೋಗಿ.',
      'mr': 'Refer म्हणजे बाळाची रुग्णालयात व्यवस्थित श्रवण चाचणी (OAE किंवा ABR) व्हायला हवी.\n• याचा अर्थ बाळ बहिरे आहे असा नाही. Refer झालेली अनेक बाळे सामान्यपणे ऐकतात.\n• लवकर जा: चाचणी 3 महिन्यांच्या वयाआधी व्हायला हवी.\n• रेफरल चिठ्ठी आणि बाळाचे कार्ड सोबत न्या.',
    },
    related: ['hospital_visit', 'oae', 'abr'],
  ),
  ChatTopic(
    id: 'hospital_visit',
    title: {
      'en': 'Going for the hospital test',
      'hi': 'अस्पताल में जाँच के लिए जाना',
      'kn': 'ಆಸ್ಪತ್ರೆ ಪರೀಕ್ಷೆಗೆ ಹೋಗುವುದು',
      'mr': 'रुग्णालयात चाचणीसाठी जाणे',
    },
    answer: {
      'en': 'For the hospital hearing test:\n• Go to the ENT / Audiology department of a government hospital (for example JNMC Belagavi).\n• Take the referral slip, the baby\'s MCP card and this app\'s report.\n• Ask for the OAE or ABR hearing test for your baby.\n• Tests for babies are usually free at government hospitals. Your ASHA worker can help you plan the visit.',
      'hi': 'अस्पताल में सुनने की जाँच के लिए:\n• किसी सरकारी अस्पताल के ENT / ऑडियोलॉजी विभाग में जाएँ (जैसे JNMC बेलगावी)।\n• रेफ़रल पर्ची, बच्चे का MCP कार्ड और इस ऐप की रिपोर्ट साथ ले जाएँ।\n• बच्चे के लिए OAE या ABR सुनने की जाँच माँगें।\n• सरकारी अस्पतालों में बच्चों की जाँच आमतौर पर मुफ़्त होती है। आपकी आशा कार्यकर्ता मदद कर सकती है।',
      'kn': 'ಆಸ್ಪತ್ರೆಯಲ್ಲಿ ಶ್ರವಣ ಪರೀಕ್ಷೆಗಾಗಿ:\n• ಸರ್ಕಾರಿ ಆಸ್ಪತ್ರೆಯ ENT / ಆಡಿಯಾಲಜಿ ವಿಭಾಗಕ್ಕೆ ಹೋಗಿ (ಉದಾ. JNMC ಬೆಳಗಾವಿ).\n• ಉಲ್ಲೇಖ ಚೀಟಿ, ಮಗುವಿನ MCP ಕಾರ್ಡ್ ಮತ್ತು ಈ ಆ್ಯಪ್‌ನ ವರದಿ ತೆಗೆದುಕೊಂಡು ಹೋಗಿ.\n• ಮಗುವಿಗೆ OAE ಅಥವಾ ABR ಶ್ರವಣ ಪರೀಕ್ಷೆ ಕೇಳಿ.\n• ಸರ್ಕಾರಿ ಆಸ್ಪತ್ರೆಗಳಲ್ಲಿ ಮಕ್ಕಳ ಪರೀಕ್ಷೆ ಸಾಮಾನ್ಯವಾಗಿ ಉಚಿತ. ನಿಮ್ಮ ಆಶಾ ಕಾರ್ಯಕರ್ತೆ ಸಹಾಯ ಮಾಡಬಹುದು.',
      'mr': 'रुग्णालयात श्रवण चाचणीसाठी:\n• सरकारी रुग्णालयाच्या ENT / ऑडिओलॉजी विभागात जा (उदा. JNMC बेळगाव).\n• रेफरल चिठ्ठी, बाळाचे MCP कार्ड आणि या अॅपचा अहवाल सोबत न्या.\n• बाळासाठी OAE किंवा ABR श्रवण चाचणी मागा.\n• सरकारी रुग्णालयांत बाळांच्या चाचण्या सहसा मोफत असतात. तुमची आशा कार्यकर्ती मदत करू शकते.',
    },
    related: ['result_refer', 'oae', 'abr'],
  ),
  ChatTopic(
    id: 'hearing_loss_help',
    title: {
      'en': 'If hearing loss is found',
      'hi': 'अगर सुनने की कमी मिले',
      'kn': 'ಶ್ರವಣ ದೋಷ ಕಂಡುಬಂದರೆ',
      'mr': 'श्रवणदोष आढळल्यास',
    },
    answer: {
      'en': 'Babies with hearing loss can learn to talk with early help:\n• hearing aids (even for small babies),\n• a cochlear implant for very deep hearing loss,\n• speech therapy and learning to communicate.\nStart before 6 months for the best result. Government schemes can help with the cost; ask the hospital or your ASHA worker.',
      'hi': 'सुनने की कमी वाले बच्चे जल्दी मदद मिलने पर बोलना सीख सकते हैं:\n• सुनने की मशीन (छोटे बच्चों के लिए भी),\n• बहुत ज़्यादा कमी में कॉक्लियर इम्प्लांट,\n• स्पीच थेरेपी और बातचीत सीखना।\nसबसे अच्छे परिणाम के लिए 6 महीने से पहले शुरू करें। सरकारी योजनाएँ खर्च में मदद करती हैं; अस्पताल या आशा कार्यकर्ता से पूछें।',
      'kn': 'ಶ್ರವಣ ದೋಷ ಇರುವ ಮಕ್ಕಳು ಬೇಗ ಸಹಾಯ ಸಿಕ್ಕರೆ ಮಾತನಾಡಲು ಕಲಿಯಬಹುದು:\n• ಶ್ರವಣ ಸಾಧನ (ಸಣ್ಣ ಮಕ್ಕಳಿಗೂ),\n• ತುಂಬಾ ಹೆಚ್ಚಿನ ದೋಷಕ್ಕೆ ಕಾಕ್ಲಿಯರ್ ಇಂಪ್ಲಾಂಟ್,\n• ಭಾಷಣ ಚಿಕಿತ್ಸೆ ಮತ್ತು ಸಂವಹನ ಕಲಿಕೆ.\nಉತ್ತಮ ಫಲಿತಾಂಶಕ್ಕೆ 6 ತಿಂಗಳ ಮೊದಲು ಶುರು ಮಾಡಿ. ಸರ್ಕಾರಿ ಯೋಜನೆಗಳು ಖರ್ಚಿಗೆ ಸಹಾಯ ಮಾಡುತ್ತವೆ; ಆಸ್ಪತ್ರೆ ಅಥವಾ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಯನ್ನು ಕೇಳಿ.',
      'mr': 'श्रवणदोष असलेली बाळे लवकर मदत मिळाली तर बोलायला शिकू शकतात:\n• श्रवणयंत्र (लहान बाळांसाठीही),\n• खूप जास्त दोष असल्यास कॉक्लियर इम्प्लांट,\n• स्पीच थेरपी आणि संवाद शिकणे.\nचांगल्या निकालासाठी 6 महिन्यांच्या आधी सुरू करा. सरकारी योजना खर्चात मदत करतात; रुग्णालय किंवा आशा कार्यकर्तीला विचारा.',
    },
    related: ['abr', 'hospital_visit', 'warning_signs'],
  ),

  // ── Growing up ──────────────────────────────────────────────────────────────
  ChatTopic(
    id: 'milestones',
    title: {'en': 'Hearing milestones', 'hi': 'सुनने के पड़ाव', 'kn': 'ಶ್ರವಣ ಹಂತಗಳು', 'mr': 'श्रवण टप्पे'},
    answer: {
      'en': 'What most babies do:\n• 0–3 months: startle at loud sounds, calm down to your voice.\n• 3–6 months: turn their eyes toward sounds, make cooing sounds.\n• 6–9 months: turn their head to sounds, babble ("ba-ba").\n• 9–12 months: respond to their name, understand "no" and "bye-bye", first words near 1 year.\nYou can check these in the app: Home, then Hearing milestone check.',
      'hi': 'ज़्यादातर बच्चे यह करते हैं:\n• 0–3 महीने: तेज़ आवाज़ पर चौंकते हैं, आपकी आवाज़ से शांत होते हैं।\n• 3–6 महीने: आवाज़ की ओर आँखें घुमाते हैं, गुनगुनाते हैं।\n• 6–9 महीने: आवाज़ की ओर सिर घुमाते हैं, "बा-बा" बोलते हैं।\n• 9–12 महीने: नाम पुकारने पर जवाब देते हैं, "नहीं" और "बाय-बाय" समझते हैं, 1 साल के आसपास पहले शब्द।\nऐप में जाँचें: होम, फिर सुनने के पड़ावों की जाँच।',
      'kn': 'ಹೆಚ್ಚಿನ ಮಕ್ಕಳು ಹೀಗೆ ಮಾಡುತ್ತಾರೆ:\n• 0–3 ತಿಂಗಳು: ಜೋರಾದ ಶಬ್ದಕ್ಕೆ ಬೆಚ್ಚುತ್ತಾರೆ, ನಿಮ್ಮ ಧ್ವನಿಗೆ ಶಾಂತವಾಗುತ್ತಾರೆ.\n• 3–6 ತಿಂಗಳು: ಶಬ್ದದ ಕಡೆ ಕಣ್ಣು ತಿರುಗಿಸುತ್ತಾರೆ, ಗುನುಗುತ್ತಾರೆ.\n• 6–9 ತಿಂಗಳು: ಶಬ್ದದ ಕಡೆ ತಲೆ ತಿರುಗಿಸುತ್ತಾರೆ, "ಬಾ-ಬಾ" ಎನ್ನುತ್ತಾರೆ.\n• 9–12 ತಿಂಗಳು: ಹೆಸರು ಕರೆದರೆ ಪ್ರತಿಕ್ರಿಯಿಸುತ್ತಾರೆ, "ಬೇಡ" ಮತ್ತು "ಬಾಯ್-ಬಾಯ್" ಅರ್ಥಮಾಡಿಕೊಳ್ಳುತ್ತಾರೆ, 1 ವರ್ಷದ ಹತ್ತಿರ ಮೊದಲ ಪದಗಳು.\nಆ್ಯಪ್‌ನಲ್ಲಿ ಪರಿಶೀಲಿಸಿ: ಮುಖಪುಟ, ನಂತರ ಶ್ರವಣ ಹಂತಗಳ ಪರಿಶೀಲನೆ.',
      'mr': 'बहुतेक बाळे हे करतात:\n• 0–3 महिने: मोठ्या आवाजाने दचकतात, तुमच्या आवाजाने शांत होतात.\n• 3–6 महिने: आवाजाकडे डोळे वळवतात, गुणगुणतात.\n• 6–9 महिने: आवाजाकडे डोके वळवतात, "बा-बा" म्हणतात.\n• 9–12 महिने: नावाने हाक मारल्यावर प्रतिसाद देतात, "नाही" आणि "बाय-बाय" समजतात, 1 वर्षाच्या जवळ पहिले शब्द.\nअॅपमध्ये तपासा: होम, नंतर श्रवण टप्पे तपासणी.',
    },
    related: ['warning_signs', 'screening_why', 'risk_factors'],
  ),
  ChatTopic(
    id: 'warning_signs',
    title: {
      'en': 'Signs of a hearing problem',
      'hi': 'सुनने की समस्या के संकेत',
      'kn': 'ಶ್ರವಣ ಸಮಸ್ಯೆಯ ಲಕ್ಷಣಗಳು',
      'mr': 'श्रवण समस्येची लक्षणे',
    },
    answer: {
      'en': 'See a doctor if your baby:\n• does not startle at loud sounds,\n• does not turn toward sounds by 6 months,\n• does not babble by 9 months,\n• does not respond to their name by 12 months,\n• has pus or fluid coming from the ear.\nTrust your feeling: if you are worried, get the hearing checked.',
      'hi': 'डॉक्टर को दिखाएँ अगर बच्चा:\n• तेज़ आवाज़ पर नहीं चौंकता,\n• 6 महीने तक आवाज़ की ओर नहीं मुड़ता,\n• 9 महीने तक "बा-बा" जैसी आवाज़ें नहीं निकालता,\n• 12 महीने तक नाम पुकारने पर जवाब नहीं देता,\n• के कान से मवाद या पानी आता है।\nअपनी भावना पर भरोसा करें: चिंता हो तो सुनने की जाँच कराएँ।',
      'kn': 'ಮಗು ಹೀಗಿದ್ದರೆ ವೈದ್ಯರನ್ನು ಕಾಣಿ:\n• ಜೋರಾದ ಶಬ್ದಕ್ಕೆ ಬೆಚ್ಚುವುದಿಲ್ಲ,\n• 6 ತಿಂಗಳಾದರೂ ಶಬ್ದದ ಕಡೆ ತಿರುಗುವುದಿಲ್ಲ,\n• 9 ತಿಂಗಳಾದರೂ "ಬಾ-ಬಾ" ಎನ್ನುವುದಿಲ್ಲ,\n• 12 ತಿಂಗಳಾದರೂ ಹೆಸರು ಕರೆದರೆ ಪ್ರತಿಕ್ರಿಯಿಸುವುದಿಲ್ಲ,\n• ಕಿವಿಯಿಂದ ಕೀವು ಅಥವಾ ನೀರು ಬರುತ್ತದೆ.\nನಿಮ್ಮ ಅನಿಸಿಕೆಯನ್ನು ನಂಬಿ: ಚಿಂತೆ ಇದ್ದರೆ ಶ್ರವಣ ತಪಾಸಣೆ ಮಾಡಿಸಿ.',
      'mr': 'बाळ असे असेल तर डॉक्टरांना दाखवा:\n• मोठ्या आवाजाने दचकत नाही,\n• 6 महिन्यांपर्यंत आवाजाकडे वळत नाही,\n• 9 महिन्यांपर्यंत "बा-बा" असे आवाज काढत नाही,\n• 12 महिन्यांपर्यंत नावाने हाक मारल्यावर प्रतिसाद देत नाही,\n• कानातून पू किंवा पाणी येते.\nतुमच्या भावनेवर विश्वास ठेवा: काळजी वाटल्यास श्रवण तपासणी करा.',
    },
    related: ['milestones', 'hospital_visit', 'risk_factors'],
  ),
  ChatTopic(
    id: 'risk_factors',
    title: {
      'en': 'Who needs extra care?',
      'hi': 'किसे ज़्यादा ध्यान चाहिए?',
      'kn': 'ಯಾರಿಗೆ ಹೆಚ್ಚು ಕಾಳಜಿ ಬೇಕು?',
      'mr': 'कोणाला जास्त काळजी हवी?',
    },
    answer: {
      'en': 'Some babies have a higher chance of hearing loss:\n• a family member with hearing loss since childhood,\n• a NICU stay of more than 5 days, or born very early or very small,\n• very high jaundice, or meningitis,\n• infections in pregnancy (like CMV or rubella),\n• differences in the ear, face or head.\nThese babies need a hearing check and regular follow-up, even after a Pass.',
      'hi': 'कुछ बच्चों में सुनने की कमी की संभावना ज़्यादा होती है:\n• परिवार में किसी को बचपन से सुनने की कमी,\n• 5 दिन से ज़्यादा NICU में रहना, या बहुत जल्दी या बहुत कम वज़न के साथ जन्म,\n• बहुत ज़्यादा पीलिया, या मेनिनजाइटिस,\n• गर्भावस्था में संक्रमण (जैसे CMV या रूबेला),\n• कान, चेहरे या सिर की बनावट में अंतर।\nइन बच्चों की सुनने की जाँच और नियमित फॉलो-अप ज़रूरी है, Pass के बाद भी।',
      'kn': 'ಕೆಲವು ಮಕ್ಕಳಲ್ಲಿ ಶ್ರವಣ ದೋಷದ ಸಾಧ್ಯತೆ ಹೆಚ್ಚು:\n• ಕುಟುಂಬದಲ್ಲಿ ಬಾಲ್ಯದಿಂದ ಶ್ರವಣ ದೋಷ ಇರುವವರು,\n• 5 ದಿನಕ್ಕಿಂತ ಹೆಚ್ಚು NICU ವಾಸ, ಅಥವಾ ತುಂಬಾ ಬೇಗ ಅಥವಾ ತುಂಬಾ ಕಡಿಮೆ ತೂಕದೊಂದಿಗೆ ಜನನ,\n• ತುಂಬಾ ಹೆಚ್ಚಿನ ಕಾಮಾಲೆ, ಅಥವಾ ಮೆನಿಂಜೈಟಿಸ್,\n• ಗರ್ಭಾವಸ್ಥೆಯಲ್ಲಿ ಸೋಂಕು (CMV ಅಥವಾ ರುಬೆಲ್ಲಾ ಹಾಗೆ),\n• ಕಿವಿ, ಮುಖ ಅಥವಾ ತಲೆಯ ರಚನೆಯಲ್ಲಿ ವ್ಯತ್ಯಾಸ.\nಈ ಮಕ್ಕಳಿಗೆ ಶ್ರವಣ ತಪಾಸಣೆ ಮತ್ತು ನಿಯಮಿತ ಅನುಸರಣೆ ಬೇಕು, Pass ಆದ ನಂತರವೂ.',
      'mr': 'काही बाळांमध्ये श्रवणदोषाची शक्यता जास्त असते:\n• कुटुंबात कोणाला लहानपणापासून श्रवणदोष,\n• 5 दिवसांपेक्षा जास्त NICU मध्ये राहणे, किंवा खूप लवकर किंवा खूप कमी वजनाने जन्म,\n• खूप जास्त कावीळ, किंवा मेनिंजाइटिस,\n• गर्भधारणेत संसर्ग (CMV किंवा रुबेला सारखा),\n• कान, चेहरा किंवा डोक्याच्या रचनेत फरक.\nया बाळांची श्रवण तपासणी आणि नियमित फॉलो-अप गरजेचा आहे, Pass नंतरही.',
    },
    related: ['screening_why', 'warning_signs', 'jaundice'],
  ),

  // ── Baby health ─────────────────────────────────────────────────────────────
  ChatTopic(
    id: 'ear_care',
    title: {
      'en': 'Caring for baby\'s ears',
      'hi': 'बच्चे के कानों की देखभाल',
      'kn': 'ಮಗುವಿನ ಕಿವಿಯ ಆರೈಕೆ',
      'mr': 'बाळाच्या कानांची काळजी',
    },
    answer: {
      'en': 'Keep baby\'s ears safe:\n• Clean only the outside of the ear with a soft damp cloth.\n• Do not put oil, cotton buds, pins or anything inside the ear.\n• Feed the baby with the head raised, not lying flat.\n• Keep the baby away from very loud sounds.',
      'hi': 'बच्चे के कान सुरक्षित रखें:\n• कान को केवल बाहर से नरम गीले कपड़े से साफ़ करें।\n• कान के अंदर तेल, ईयरबड, पिन या कुछ भी न डालें।\n• दूध पिलाते समय बच्चे का सिर ऊँचा रखें, सीधा लिटाकर नहीं।\n• बच्चे को बहुत तेज़ आवाज़ों से दूर रखें।',
      'kn': 'ಮಗುವಿನ ಕಿವಿಯನ್ನು ಸುರಕ್ಷಿತವಾಗಿ ಇಡಿ:\n• ಕಿವಿಯ ಹೊರಭಾಗವನ್ನು ಮಾತ್ರ ಮೃದುವಾದ ಒದ್ದೆ ಬಟ್ಟೆಯಿಂದ ಸ್ವಚ್ಛಗೊಳಿಸಿ.\n• ಕಿವಿಯ ಒಳಗೆ ಎಣ್ಣೆ, ಇಯರ್‌ಬಡ್, ಪಿನ್ ಅಥವಾ ಏನನ್ನೂ ಹಾಕಬೇಡಿ.\n• ಹಾಲು ಕುಡಿಸುವಾಗ ಮಗುವಿನ ತಲೆ ಎತ್ತರದಲ್ಲಿರಲಿ, ಚಪ್ಪಟೆ ಮಲಗಿಸಬೇಡಿ.\n• ಮಗುವನ್ನು ತುಂಬಾ ಜೋರಾದ ಶಬ್ದಗಳಿಂದ ದೂರವಿಡಿ.',
      'mr': 'बाळाचे कान सुरक्षित ठेवा:\n• कानाचा फक्त बाहेरचा भाग मऊ ओल्या कापडाने स्वच्छ करा.\n• कानात तेल, इअरबड, पिन किंवा काहीही घालू नका.\n• दूध पाजताना बाळाचे डोके उंच ठेवा, सपाट झोपवून नाही.\n• बाळाला खूप मोठ्या आवाजापासून दूर ठेवा.',
    },
    related: ['ear_infection', 'noise', 'feeding'],
  ),
  ChatTopic(
    id: 'vaccines',
    title: {'en': 'Vaccines', 'hi': 'टीके', 'kn': 'ಲಸಿಕೆಗಳು', 'mr': 'लसी'},
    answer: {
      'en': 'Vaccines protect your baby from serious illnesses.\n• Follow the dates on the baby\'s MCP card: at birth, 6, 10 and 14 weeks, 9 months and 16–24 months.\n• The measles–rubella (MR) vaccine also prevents illnesses that can cause hearing loss.\n• Vaccines are free at government health centres. Ask your ASHA or ANM.',
      'hi': 'टीके बच्चे को गंभीर बीमारियों से बचाते हैं।\n• बच्चे के MCP कार्ड पर लिखी तारीखों पर टीके लगवाएँ: जन्म पर, 6, 10 और 14 हफ़्ते, 9 महीने और 16–24 महीने।\n• खसरा–रूबेला (MR) का टीका उन बीमारियों से भी बचाता है जिनसे सुनने की कमी हो सकती है।\n• सरकारी स्वास्थ्य केंद्रों में टीके मुफ़्त हैं। अपनी आशा या ANM से पूछें।',
      'kn': 'ಲಸಿಕೆಗಳು ಮಗುವನ್ನು ಗಂಭೀರ ಕಾಯಿಲೆಗಳಿಂದ ರಕ್ಷಿಸುತ್ತವೆ.\n• ಮಗುವಿನ MCP ಕಾರ್ಡ್‌ನಲ್ಲಿರುವ ದಿನಾಂಕಗಳಂತೆ ಹಾಕಿಸಿ: ಹುಟ್ಟಿದಾಗ, 6, 10 ಮತ್ತು 14 ವಾರ, 9 ತಿಂಗಳು ಮತ್ತು 16–24 ತಿಂಗಳು.\n• ದಡಾರ–ರುಬೆಲ್ಲಾ (MR) ಲಸಿಕೆ ಶ್ರವಣ ದೋಷ ತರಬಹುದಾದ ಕಾಯಿಲೆಗಳನ್ನೂ ತಡೆಯುತ್ತದೆ.\n• ಸರ್ಕಾರಿ ಆರೋಗ್ಯ ಕೇಂದ್ರಗಳಲ್ಲಿ ಲಸಿಕೆ ಉಚಿತ. ನಿಮ್ಮ ಆಶಾ ಅಥವಾ ANM ಅವರನ್ನು ಕೇಳಿ.',
      'mr': 'लसी बाळाचे गंभीर आजारांपासून रक्षण करतात.\n• बाळाच्या MCP कार्डवरील तारखांप्रमाणे लसी द्या: जन्मावेळी, 6, 10 आणि 14 आठवडे, 9 महिने आणि 16–24 महिने.\n• गोवर–रुबेला (MR) लस श्रवणदोष आणू शकणाऱ्या आजारांपासूनही वाचवते.\n• सरकारी आरोग्य केंद्रांत लसी मोफत आहेत. तुमच्या आशा किंवा ANM ला विचारा.',
    },
    related: ['fever', 'feeding', 'risk_factors'],
  ),
  ChatTopic(
    id: 'newborn_care',
    title: {
      'en': 'Newborn care: warmth and cord',
      'hi': 'नवजात की देखभाल: गर्माहट और नाल',
      'kn': 'ನವಜಾತ ಶಿಶುವಿನ ಆರೈಕೆ: ಬೆಚ್ಚಗೆ ಮತ್ತು ಹೊಕ್ಕುಳ ಬಳ್ಳಿ',
      'mr': 'नवजात बाळाची काळजी: ऊब आणि नाळ',
    },
    answer: {
      'en': 'Simple care for a newborn:\n• Start breastfeeding within 1 hour of birth.\n• Keep the baby warm: skin-to-skin on the mother\'s chest, and cover the head and feet.\n• Keep the cord clean and dry. Do not put anything on it.\n• Wait at least 24 hours before the first bath.\n• Wash your hands before touching the baby.',
      'hi': 'नवजात की आसान देखभाल:\n• जन्म के 1 घंटे के अंदर स्तनपान शुरू करें।\n• बच्चे को गर्म रखें: माँ की छाती से त्वचा से त्वचा लगाकर रखें, सिर और पैर ढकें।\n• नाल को साफ़ और सूखा रखें। उस पर कुछ भी न लगाएँ।\n• पहला स्नान कम से कम 24 घंटे बाद कराएँ।\n• बच्चे को छूने से पहले हाथ धोएँ।',
      'kn': 'ನವಜಾತ ಶಿಶುವಿಗೆ ಸರಳ ಆರೈಕೆ:\n• ಹುಟ್ಟಿದ 1 ಗಂಟೆಯೊಳಗೆ ಎದೆಹಾಲು ಕುಡಿಸಲು ಶುರು ಮಾಡಿ.\n• ಮಗುವನ್ನು ಬೆಚ್ಚಗೆ ಇಡಿ: ತಾಯಿಯ ಎದೆಗೆ ಚರ್ಮಕ್ಕೆ ಚರ್ಮ ತಾಗುವಂತೆ ಇಡಿ, ತಲೆ ಮತ್ತು ಕಾಲು ಮುಚ್ಚಿ.\n• ಹೊಕ್ಕುಳ ಬಳ್ಳಿಯನ್ನು ಸ್ವಚ್ಛವಾಗಿ ಮತ್ತು ಒಣಗಿರುವಂತೆ ಇಡಿ. ಅದರ ಮೇಲೆ ಏನನ್ನೂ ಹಚ್ಚಬೇಡಿ.\n• ಮೊದಲ ಸ್ನಾನಕ್ಕೆ ಕನಿಷ್ಠ 24 ಗಂಟೆ ಕಾಯಿರಿ.\n• ಮಗುವನ್ನು ಮುಟ್ಟುವ ಮೊದಲು ಕೈ ತೊಳೆಯಿರಿ.',
      'mr': 'नवजात बाळाची सोपी काळजी:\n• जन्मानंतर 1 तासाच्या आत स्तनपान सुरू करा.\n• बाळाला उबदार ठेवा: आईच्या छातीशी त्वचेला त्वचा लावून ठेवा, डोके आणि पाय झाका.\n• नाळ स्वच्छ आणि कोरडी ठेवा. तिच्यावर काहीही लावू नका.\n• पहिली अंघोळ किमान 24 तासांनी घाला.\n• बाळाला स्पर्श करण्यापूर्वी हात धुवा.',
    },
    related: ['feeding', 'jaundice', 'vaccines'],
  ),
  ChatTopic(
    id: 'feeding',
    title: {'en': 'Feeding and ears', 'hi': 'दूध पिलाना और कान', 'kn': 'ಹಾಲು ಕುಡಿಸುವುದು ಮತ್ತು ಕಿವಿ', 'mr': 'दूध पाजणे आणि कान'},
    answer: {
      'en': '• Give only breast milk for the first 6 months: no water, honey or other milk.\n• Hold the baby with the head higher than the tummy while feeding.\n• Never leave a bottle in the baby\'s mouth while the baby lies flat. Milk can go into the ear and cause an infection.',
      'hi': '• पहले 6 महीने केवल माँ का दूध दें: पानी, शहद या दूसरा दूध नहीं।\n• दूध पिलाते समय बच्चे का सिर पेट से ऊँचा रखें।\n• बच्चे को लिटाकर मुँह में बोतल कभी न छोड़ें। दूध कान में जाकर संक्रमण कर सकता है।',
      'kn': '• ಮೊದಲ 6 ತಿಂಗಳು ತಾಯಿಯ ಹಾಲು ಮಾತ್ರ ಕೊಡಿ: ನೀರು, ಜೇನು ಅಥವಾ ಬೇರೆ ಹಾಲು ಬೇಡ.\n• ಹಾಲು ಕುಡಿಸುವಾಗ ಮಗುವಿನ ತಲೆ ಹೊಟ್ಟೆಗಿಂತ ಎತ್ತರದಲ್ಲಿರಲಿ.\n• ಮಗುವನ್ನು ಮಲಗಿಸಿ ಬಾಯಲ್ಲಿ ಬಾಟಲಿ ಬಿಡಬೇಡಿ. ಹಾಲು ಕಿವಿಗೆ ಹೋಗಿ ಸೋಂಕು ಆಗಬಹುದು.',
      'mr': '• पहिले 6 महिने फक्त आईचे दूध द्या: पाणी, मध किंवा दुसरे दूध नाही.\n• दूध पाजताना बाळाचे डोके पोटापेक्षा उंच ठेवा.\n• बाळाला झोपवून तोंडात बाटली कधीही सोडू नका. दूध कानात जाऊन संसर्ग होऊ शकतो.',
    },
    related: ['ear_care', 'ear_infection', 'vaccines'],
  ),
  ChatTopic(
    id: 'noise',
    title: {'en': 'Loud noise', 'hi': 'तेज़ आवाज़', 'kn': 'ಜೋರಾದ ಶಬ್ದ', 'mr': 'मोठा आवाज'},
    answer: {
      'en': 'Very loud sounds can harm a baby\'s hearing.\n• Keep the baby far from firecrackers, loudspeakers and DJ music.\n• Keep the TV and phone volume low. Do not use earphones on a baby.\n• If you must be near loud sounds, cover the baby\'s ears.',
      'hi': 'बहुत तेज़ आवाज़ें बच्चे के सुनने को नुकसान पहुँचा सकती हैं।\n• बच्चे को पटाखों, लाउडस्पीकर और DJ संगीत से दूर रखें।\n• टीवी और फ़ोन की आवाज़ कम रखें। बच्चे को ईयरफ़ोन न लगाएँ।\n• तेज़ आवाज़ के पास रहना पड़े तो बच्चे के कान ढक दें।',
      'kn': 'ತುಂಬಾ ಜೋರಾದ ಶಬ್ದಗಳು ಮಗುವಿನ ಶ್ರವಣಕ್ಕೆ ಹಾನಿ ಮಾಡಬಹುದು.\n• ಮಗುವನ್ನು ಪಟಾಕಿ, ಧ್ವನಿವರ್ಧಕ ಮತ್ತು DJ ಸಂಗೀತದಿಂದ ದೂರವಿಡಿ.\n• ಟಿವಿ ಮತ್ತು ಫೋನ್ ಶಬ್ದ ಕಡಿಮೆ ಇಡಿ. ಮಗುವಿಗೆ ಇಯರ್‌ಫೋನ್ ಹಾಕಬೇಡಿ.\n• ಜೋರಾದ ಶಬ್ದದ ಹತ್ತಿರ ಇರಬೇಕಾದರೆ ಮಗುವಿನ ಕಿವಿ ಮುಚ್ಚಿ.',
      'mr': 'खूप मोठे आवाज बाळाच्या ऐकण्याला इजा करू शकतात.\n• बाळाला फटाके, लाऊडस्पीकर आणि DJ संगीतापासून दूर ठेवा.\n• टीव्ही आणि फोनचा आवाज कमी ठेवा. बाळाला इअरफोन लावू नका.\n• मोठ्या आवाजाजवळ राहावे लागले तर बाळाचे कान झाका.',
    },
    related: ['ear_care', 'warning_signs', 'milestones'],
  ),

  // ── Using the app ───────────────────────────────────────────────────────────
  ChatTopic(
    id: 'app_help',
    title: {'en': 'Using the app', 'hi': 'ऐप का उपयोग', 'kn': 'ಆ್ಯಪ್ ಬಳಕೆ', 'mr': 'अॅप कसे वापरावे'},
    answer: {
      'en': 'How to use Baalshravya:\n1. Add your baby (name and date of birth).\n2. Start the hearing check from Home.\n3. See the result and the next step on Home.\n4. Open "Child record & reports" to see and share reports.\n5. Get reminders for re-checks and visits.\nThe app works without internet and saves everything when you are online again.',
      'hi': 'बालश्रव्य का उपयोग कैसे करें:\n1. अपने बच्चे को जोड़ें (नाम और जन्म तिथि)।\n2. होम से सुनने की जाँच शुरू करें।\n3. होम पर परिणाम और अगला कदम देखें।\n4. रिपोर्ट देखने और भेजने के लिए "बच्चे का रिकॉर्ड और रिपोर्ट" खोलें।\n5. दोबारा जाँच और मुलाक़ात के रिमाइंडर पाएँ।\nऐप बिना इंटरनेट के चलता है और इंटरनेट आने पर सब सहेज लेता है।',
      'kn': 'ಬಾಲಶ್ರವ್ಯ ಬಳಸುವುದು ಹೇಗೆ:\n1. ನಿಮ್ಮ ಮಗುವನ್ನು ಸೇರಿಸಿ (ಹೆಸರು ಮತ್ತು ಹುಟ್ಟಿದ ದಿನಾಂಕ).\n2. ಮುಖಪುಟದಿಂದ ಶ್ರವಣ ತಪಾಸಣೆ ಶುರು ಮಾಡಿ.\n3. ಮುಖಪುಟದಲ್ಲಿ ಫಲಿತಾಂಶ ಮತ್ತು ಮುಂದಿನ ಹಂತ ನೋಡಿ.\n4. ವರದಿಗಳನ್ನು ನೋಡಲು ಮತ್ತು ಹಂಚಲು "ಮಗುವಿನ ದಾಖಲೆ ಮತ್ತು ವರದಿಗಳು" ತೆರೆಯಿರಿ.\n5. ಮರು ತಪಾಸಣೆ ಮತ್ತು ಭೇಟಿಗಳಿಗೆ ಜ್ಞಾಪನೆ ಪಡೆಯಿರಿ.\nಆ್ಯಪ್ ಇಂಟರ್ನೆಟ್ ಇಲ್ಲದೆ ಕೆಲಸ ಮಾಡುತ್ತದೆ, ಇಂಟರ್ನೆಟ್ ಬಂದಾಗ ಎಲ್ಲವನ್ನೂ ಉಳಿಸುತ್ತದೆ.',
      'mr': 'बालश्रव्य कसे वापरावे:\n1. तुमच्या बाळाची नोंद करा (नाव आणि जन्मतारीख).\n2. होममधून श्रवण तपासणी सुरू करा.\n3. होमवर निकाल आणि पुढची पायरी पाहा.\n4. अहवाल पाहण्यासाठी आणि पाठवण्यासाठी "बाळाची नोंद आणि अहवाल" उघडा.\n5. पुन्हा तपासणी आणि भेटींच्या आठवणी मिळवा.\nअॅप इंटरनेटशिवाय चालते आणि इंटरनेट आल्यावर सर्व जतन करते.',
    },
    related: ['screening_how', 'questionnaire', 'milestones'],
  ),
];
