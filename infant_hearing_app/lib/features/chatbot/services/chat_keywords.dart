// How the assistant recognises a question (the answers are in chat_topics.dart).
//
// Keywords may be in any of the four languages and always match whole words:
//   'oae'          the word "oae"
//   'vaccin*'      any word starting with "vaccin" (vaccine, vaccination…)
//   'ear pain'     the words "ear pain" next to each other
//   'कान* की देखभाल' a word starting with "कान", then "की", then "देखभाल"
// Spelling variants are matched for you: upper/lower case, punctuation,
// Hindi nukta (ज़ = ज), chandrabindu (ँ = ं), zero-width joiners and Indian digits.
//
// Weights:
//   5  unmistakable on its own (a medical or app word). For danger signs it
//      always shows the urgent answer first.
//   4  clear in this app; answered alone unless the question is clearly about
//      something else (see chatOffTopicWords).
//   3  likely; needs a baby or health word in the question (chatDomainWords)
//      or an ongoing conversation about the baby.
//   1–2 hints that add up.
// A word that is part of a longer matching keyword counts only once.

const chatTopicKeywords = <String, Map<String, int>>{
  'danger_signs': {
    'danger signs': 5, 'danger sign': 5, 'seizure*': 5, 'convulsion*': 5, 'unconscious': 5, 'not breathing': 5,
    'stopped breathing': 5, 'ambulance': 5, 'chest indrawing': 5, 'indrawing': 5, 'lethargic': 5, 'having fits': 5,
    'has fits': 5, 'getting fits': 5, 'turned blue': 5, 'vomits everything': 5, 'green vomit*': 5, 'emergency': 4, 'danger': 4, 'dangerous': 4,
    'breathing fast': 4, 'fast breathing': 4, 'difficulty breathing': 4, 'not feeding': 4, 'not drinking': 4,
    'not moving': 4, 'very sleepy': 4, 'drowsy': 4, '108': 4, 'fits': 3, 'urgent': 3, 'very cold': 3, 'serious': 2,
    // Hindi
    'बेहोश': 5, 'एम्बुलेंस': 5, 'एंबुलेंस': 5, 'मिर्गी': 5, 'मिरगी': 5, 'दौरे पड*': 5, 'दौरा पड*': 5, 'झटके आ*': 5,
    'खतरे के संकेत': 5, 'सांस नहीं': 5, 'दूध नहीं पी*': 5, 'खतरनाक': 4, 'खतर*': 4, 'तेज सांस': 4, 'बहुत सुस्त': 4,
    'दौरे': 2, 'दौरा': 2, 'झटके': 2,
    // Kannada
    'ಫಿಟ್ಸ್': 5, 'ಮೂರ್ಛೆ*': 5, 'ಸೆಳವು*': 5, 'ಆಂಬ್ಯುಲೆನ್ಸ್*': 5, 'ಅಪಾಯದ ಲಕ್ಷಣ*': 5, 'ಪ್ರಜ್ಞೆ ತಪ್ಪ*': 5,
    'ಉಸಿರಾಡುತ್ತಿಲ್ಲ': 5, 'ಹಾಲು ಕುಡಿಯುತ್ತಿಲ್ಲ': 5, 'ಅಪಾಯದ': 4, 'ತುರ್ತು*': 4, 'ವೇಗವಾಗಿ ಉಸಿರಾಡ*': 4,
    'ಪ್ರಜ್ಞೆ*': 3, 'ಸೆಳೆತ*': 3,
    // Marathi
    'बेशुद्ध*': 5, 'रुग्णवाहिका*': 5, 'फेफरे': 5, 'फिट्स': 5, 'झटके येत*': 5, 'झटका येत*': 5, 'फीट येत*': 5,
    'धोक्याची लक्षणे': 5, 'दूध पीत नाही': 5, 'श्वास घेत नाही': 5, 'धोक्याच*': 4, 'तातडी*': 4, 'झटक*': 2, 'फीट': 2,
  },
  'fever': {
    'fever': 4, 'feverish': 4, 'high temperature': 4, 'thermometer': 4, 'feels hot': 4, 'head is hot': 4,
    'body is hot': 4, 'temperature': 3, 'is hot': 2, 'hot': 1,
    'बुखार': 4, 'bukhar': 4, 'bukhaar': 4, 'ताप': 4, 'बदन गरम': 4, 'तापमान': 3, 'गरम': 1,
    'ಜ್ವರ*': 4, 'ಮೈ ಬಿಸಿ': 4, 'ತಾಪಮಾನ*': 3, 'ಬಿಸಿ': 1,
    'तापा*': 4, 'अंग गरम': 4,
  },
  'cough_cold': {
    'cough*': 4, 'cough syrup': 5, 'runny nose': 4, 'blocked nose': 4, 'stuffy nose': 4, 'phlegm': 4, 'wheez*': 4,
    'cold': 3, 'sneez*': 3, 'mucus': 3, 'nose': 1,
    'खांसी': 4, 'खासी': 4, 'khansi': 4, 'जुकाम': 4, 'jukam': 4, 'नाक बह*': 4, 'बलगम': 4, 'सर्दी': 3, 'sardi': 3,
    'नाक': 1,
    'ಕೆಮ್ಮು*': 4, 'ಕೆಮ್ಮಿನ': 4, 'ನೆಗಡಿ*': 4, 'ಮೂಗು ಸೋರ*': 4, 'ಕಫ*': 4, 'ಶೀತ*': 3, 'ಮೂಗು*': 1,
    'खोकला*': 4, 'खोकल्या*': 4, 'नाक गळ*': 4, 'कफ': 4,
  },
  'diarrhoea': {
    'diarrh*': 5, 'loose motion*': 5, 'loose stool*': 5, 'watery stool*': 5, 'blood in stool': 5, 'ors': 4,
    'dehydrat*': 4,
    'stool*': 2, 'potty': 2, 'motion*': 1,
    'दस्त': 5, 'dast': 5, 'डायरिया': 5, 'पतले दस्त': 5, 'पतला मल': 5, 'ओआरएस': 4, 'मल': 2,
    'ಭೇದಿ*': 5, 'ಅತಿಸಾರ*': 5, 'ನೀರಿನಂತಹ ಮಲ': 5, 'ಮಲ*': 2,
    'जुलाब*': 5, 'अतिसार*': 5, 'हगवण*': 5, 'पातळ शौच*': 5, 'शौच*': 2,
  },
  'jaundice': {
    'jaundice': 5, 'bilirubin': 5, 'phototherapy': 5, 'yellow': 3, 'yellowish': 3, 'skin': 1, 'eyes': 1,
    'पीलिया': 5, 'piliya': 5, 'peeliya': 5, 'पीलापन': 4, 'पीला': 3, 'पीली': 3, 'पीले': 3, 'त्वचा': 1, 'आंख*': 1,
    'ಕಾಮಾಲೆ*': 5, 'ಜಾಂಡೀಸ್*': 5, 'ಹಳದಿ*': 3, 'ಚರ್ಮ*': 1, 'ಕಣ್ಣು*': 1,
    'कावीळ*': 5, 'पिवळ*': 3, 'डोळे': 1,
  },
  'ear_infection': {
    'ear infection*': 5, 'ear pain': 5, 'earache': 5, 'ear discharge': 5, 'pus': 4, 'discharge': 3, 'infection*': 2,
    'pain': 2, 'fluid': 2, 'pulling': 2, 'crying': 1, 'ear': 1, 'ears': 1,
    'कान में दर्द': 5, 'कान दर्द': 5, 'कान बह*': 5, 'कान से पानी': 5, 'मवाद': 5, 'पस': 3, 'संक्रमण': 2, 'इन्फेक्शन': 2,
    'दर्द': 2, 'कान': 1, 'kaan': 1,
    'ಕಿವಿ ನೋವು': 5, 'ಕಿವಿ ಸೋರ*': 5, 'ಕಿವಿಯಿಂದ ಕೀವು': 5, 'ಕೀವು*': 5, 'ಸೋಂಕು*': 2, 'ನೋವು*': 2, 'ಸೋರ*': 2, 'ಕಿವಿ*': 1,
    'कान दुख*': 5, 'कानातून पाणी': 5, 'कानातून पू': 5, 'पू': 4, 'संसर्ग*': 2, 'दुख*': 2, 'कान*': 1,
  },
  'screening_why': {
    'why': 2, 'important': 2, 'necessary': 2, 'is it necessary': 3, 'importance': 3, 'benefit*': 2, 'need': 1,
    'needed': 1, 'early': 1, 'when should i': 3, 'when': 1, 'hearing test*': 1, 'hearing': 1,
    'क्यों': 2, 'जरूरी': 2, 'आवश्यक': 2, 'महत्व*': 2, 'फायदा': 2, 'लाभ': 2, 'जल्दी': 1, 'कब': 1,
    'ಏಕೆ': 2, 'ಯಾಕೆ': 2, 'ಮುಖ್ಯ*': 2, 'ಅಗತ್ಯ*': 2, 'ಲಾಭ*': 2, 'ಪ್ರಯೋಜನ*': 2, 'ಬೇಗ': 1, 'ಯಾವಾಗ': 1,
    'महत्त्वाच*': 3, 'महत्त्व*': 2, 'गरज*': 2, 'आवश्यक*': 2, 'फायदा*': 2, 'लवकर': 1, 'कधी': 1,
  },
  'screening_how': {
    'hearing screening': 3, 'screening': 3, 'hearing check*': 3, 'hearing test*': 3, 'what happens': 2,
    'process': 2, 'steps': 2, 'procedure': 2, 'how long': 2, 'hurt*': 2, 'painful': 2, 'at home': 2, 'how': 1,
    'check*': 1, 'test*': 1, 'done': 1, 'work*': 1, 'minutes': 1, 'safe': 1,
    'सुनने की जांच': 3, 'स्क्रीनिंग': 3, 'जांच': 2, 'प्रक्रिया': 2, 'दर्द होता': 2, 'घर पर': 2, 'टेस्ट': 1, 'कैसे': 1,
    'होती': 1, 'होता': 1,
    'ಶ್ರವಣ ತಪಾಸಣೆ*': 3, 'ಸ್ಕ್ರೀನಿಂಗ್*': 3, 'ತಪಾಸಣೆ*': 2, 'ಪ್ರಕ್ರಿಯೆ*': 2, 'ನೋವಾಗ*': 2, 'ಮನೆಯಲ್ಲಿ': 2, 'ಪರೀಕ್ಷೆ*': 1,
    'ಹೇಗೆ': 1, 'ನಡೆಯ*': 1,
    'तपासणीचे टप्पे': 4, 'श्रवण तपासणी*': 3, 'तपासणी*': 2, 'दुखते': 2, 'दुखेल': 2, 'घरी': 2, 'चाचणी*': 1, 'कशी': 1,
    'कसे': 1, 'कसा': 1, 'होते': 1,
  },
  'questionnaire': {
    'questionnaire*': 5, 'how many questions': 4, 'questions': 2, 'yes or no': 2, 'question': 1, 'form': 1,
    'answer*': 1,
    'प्रश्नावली*': 5, 'सवाल': 2, 'प्रश्न': 1, 'उत्तर*': 1,
    'ಪ್ರಶ್ನಾವಳಿ*': 5, 'ಪ್ರಶ್ನೆ*': 1, 'ಉತ್ತರ*': 1,
  },
  'boa': {
    'boa': 5, 'behavioural observation': 5, 'behavioral observation': 5, 'sound test': 3, 'test sounds': 3,
    'observation': 2, 'camera': 2, 'video': 2, 'record*': 1,
    'बीओए': 5, 'कैमरा': 2, 'वीडियो': 2, 'रिकॉर्ड*': 1,
    'ಬಿಒಎ': 5, 'ಕ್ಯಾಮೆರಾ*': 2, 'ವಿಡಿಯೋ*': 2, 'ರೆಕಾರ್ಡ್*': 1,
    'कॅमेरा*': 2, 'व्हिडिओ*': 2, 'रेकॉर्ड*': 1,
  },
  'oae': {'oae': 5, 'o a e': 5, 'otoacoustic': 5, 'emission*': 2, 'ओएई': 5, 'ಒಎಇ': 5},
  'abr': {
    'abr': 5, 'a b r': 5, 'bera': 5, 'assr': 5, 'brainstem': 5, 'nerve': 2,
    'एबीआर': 5, 'बेरा': 5, 'नस': 2, 'ಎಬಿಆರ್': 5, 'ನರ*': 2, 'मज्जातंतू*': 2,
  },
  'result_pass': {
    'pass result': 5, 'pass': 4, 'passed': 4, 'normal result': 4,
    'पास': 4, 'ಪಾಸ್*': 4,
    'result*': 1, 'परिणाम': 1, 'रिजल्ट': 1, 'नतीजा': 1, 'ಫಲಿತಾಂಶ*': 1, 'निकाल*': 1,
  },
  'result_monitor': {
    'monitor result': 5, 'monitor': 4, 'monitoring': 4, 'recheck': 3, 're check': 3, 'repeat': 2, 'again': 1,
    'मॉनिटर': 4, 'निगरानी': 4, 'दोबारा': 2, 'फिर से': 1,
    'ಮಾನಿಟರ್*': 4, 'ಮರು ತಪಾಸಣೆ': 3, 'ಮತ್ತೆ': 1,
    'पुन्हा': 1,
    'result*': 1, 'परिणाम': 1, 'रिजल्ट': 1, 'नतीजा': 1, 'ಫಲಿತಾಂಶ*': 1, 'निकाल*': 1,
  },
  'result_refer': {
    'refer result': 5, 'refer': 4, 'referred': 4, 'referral': 4, 'failed': 3, 'fail': 3, 'not pass*': 3,
    'रेफर*': 4, 'फेल': 3, 'ರೆಫರ್*': 4, 'ಫೇಲ್*': 3, 'नापास': 3,
    'result*': 1, 'परिणाम': 1, 'रिजल्ट': 1, 'नतीजा': 1, 'ಫಲಿತಾಂಶ*': 1, 'निकाल*': 1,
  },
  'hospital_visit': {
    'jnmc': 5, 'audiologist': 5, 'audiology': 5, 'opd': 5, 'appointment*': 4, 'ent': 4, 'which hospital': 4,
    'book': 3, 'booking': 3, 'cost': 3, 'fees': 3, 'kle': 3, 'hospital': 2, 'where': 2, 'visit': 2, 'slip': 2,
    'documents': 2, 'free': 2, 'nearest': 2, 'nearby': 2, 'aspatal': 2, 'go': 1,
    'अपॉइंटमेंट': 4, 'कौन सा अस्पताल': 4, 'बुक': 3, 'खर्च': 3, 'पास में': 3, 'अस्पताल': 2, 'कहां': 2, 'पर्ची': 2,
    'मुफ्त': 2,
    'ಅಪಾಯಿಂಟ್*': 4, 'ಬುಕ್*': 3, 'ಖರ್ಚು*': 3, 'ಆಸ್ಪತ್ರೆ*': 2, 'ಎಲ್ಲಿ': 2, 'ಚೀಟಿ*': 2, 'ಉಚಿತ*': 2, 'ಹತ್ತಿರ*': 2,
    'खर्च*': 3, 'रुग्णालय*': 2, 'दवाखान*': 2, 'कुठे': 2, 'चिठ्ठी*': 2, 'मोफत': 2, 'जवळ*': 2,
  },
  'hearing_loss_help': {
    'hearing aid*': 5, 'cochlear': 5, 'speech therapy': 5, 'sign language': 5, 'implant*': 4, 'treatment': 3,
    'cure': 3, 'cured': 3, 'curable': 3, 'therapy': 3, 'hearing loss': 3, 'machine': 2, 'scheme*': 2, 'help': 1,
    'सुनने की मशीन': 5, 'कान की मशीन': 5, 'इम्प्लांट': 4, 'इलाज': 3, 'उपचार': 3, 'मशीन': 3, 'थेरेपी': 3,
    'सुनने की कमी': 3, 'योजना': 2, 'ठीक हो*': 2,
    'ಶ್ರವಣ ಸಾಧನ*': 5, 'ಇಂಪ್ಲಾಂಟ್*': 4, 'ಚಿಕಿತ್ಸೆ*': 3, 'ಸಾಧನ*': 3, 'ಶ್ರವಣ ದೋಷ': 3, 'ಯೋಜನೆ*': 2, 'ಗುಣ*': 2,
    'श्रवणयंत्र*': 5, 'उपचार*': 3, 'यंत्र*': 3, 'थेरपी*': 3, 'श्रवणदोष*': 3, 'योजना*': 2, 'बरे होई*': 2,
  },
  'milestones': {
    'milestone*': 5, 'start talking': 4, 'start speaking': 4, 'development': 3, 'developmental': 3, 'babbl*': 3,
    'first word*': 3, 'should be able': 3, 'month old': 2, 'months old': 2, 'coo': 2, 'cooing': 2, 'when do': 2,
    'when does': 2, 'when will': 2, 'when should': 2, 'month*': 1, 'talk*': 1, 'speak*': 1, 'words': 1, 'name': 1, 'normal': 1,
    'age': 1, 'what can': 1, 'what age': 2, 'which age': 2,
    // "When should my baby turn to sounds?" (a "not" in front is a warning sign, below)
    'turn* to sound*': 3, 'turn* toward* sound*': 3, 'turn* to voice*': 3, 'turn* toward* voice*': 3,
    'respond* to sound*': 3, 'react* to sound*': 3,
    'आवाज* की ओर': 3, 'आवाज* की तरफ': 3, 'ಶಬ್ದದ ಕಡೆ': 3, 'ಧ್ವನಿಯ ಕಡೆ': 3, 'आवाजाकडे': 3,
    'पडाव*': 5, 'मील के पत्थर': 5, 'विकास': 3, 'पहला शब्द': 3, 'बोल*': 1, 'महीने': 1, 'कब': 1, 'शुरू': 1,
    'ಮೈಲಿಗಲ್ಲು*': 5, 'ಬೆಳವಣಿಗೆ*': 3, 'ಮೊದಲ ಪದ*': 3, 'ಹಂತ*': 2, 'ಮಾತನಾಡ*': 1, 'ತಿಂಗಳ*': 1, 'ಯಾವಾಗ': 1,
    'श्रवण टप्प*': 5, 'विकासाचे टप्पे': 5, 'टप्प*': 3, 'विकास*': 3, 'पहिला शब्द': 3, 'बोलायला लाग*': 3, 'बोलायला': 1,
    'महिन्या*': 1, 'कधी': 1,
  },
  'warning_signs': {
    'warning signs': 5, 'symptom*': 4, 'warning': 4, 'not respond*': 4, 'no response': 4, 'not hearing': 4,
    'cannot hear': 4, 'can t hear': 4, 'does not hear': 4, 'doesn t hear': 4, 'not hear': 4, 'signs': 4,
    'baby hear*': 3, 'not talking': 3, 'not speaking': 3, 'does not talk': 3, 'doesn t talk': 3, 'deaf': 3,
    'deafness': 3, 'sign': 2, 'can hear': 2, 'respond*': 2, 'react*': 2, 'startle*': 2, 'worried': 2, 'worry': 2,
    'concern*': 2, 'ignore*': 2, 'how do i know': 2, 'hear': 1, 'sound*': 1, 'voice': 1, 'not': 1, 'doesn t': 1,
    'not turn*': 4, 'doesn t turn*': 4, 'won t turn*': 4, 'never turn*': 4,
    'नहीं मुड*': 4, 'ತಿರುಗುವುದಿಲ್ಲ': 4, 'ತಿರುಗುತ್ತಿಲ್ಲ': 4, 'वळत नाही': 4,
    'behra': 3, 'नहीं सुन*': 4, 'सुनता नहीं': 4, 'सुनती नहीं': 4, 'सुन सकता': 3, 'सुन सकती': 3, 'सुन पा*': 3,
    'बोलता नहीं': 3, 'बोलती नहीं': 3, 'बहर*': 3, 'लक्षण*': 3, 'संकेत': 3,
    'प्रतिक्रिया': 2, 'चिंता': 2, 'आवाज*': 1, 'जवाब': 1, 'नहीं': 1,
    'ಕೇಳಿಸುವುದಿಲ್ಲ': 4, 'ಕೇಳುವುದಿಲ್ಲ': 4, 'ಕೇಳಿಸುತ್ತಿಲ್ಲ': 4, 'ಕೇಳಿಸುತ್ತದೆಯೇ': 3, 'ಕೇಳುತ್ತದೆಯೇ': 3,
    'ಮಾತನಾಡುವುದಿಲ್ಲ': 3, 'ಮಾತನಾಡುತ್ತಿಲ್ಲ': 3, 'ಲಕ್ಷಣ*': 3, 'ಕಿವುಡ*': 3, 'ಪ್ರತಿಕ್ರಿಯಿಸ*': 2,
    'ಸ್ಪಂದಿಸ*': 2, 'ಚಿಂತೆ*': 2, 'ಶಬ್ದ*': 1, 'ಇಲ್ಲ': 1,
    'ऐकत नाही': 4, 'ऐकू येत नाही': 4, 'ऐकू येते': 3, 'बोलत नाही': 3, 'बहिर*': 3, 'लक्षणे': 3, 'प्रतिसाद': 2, 'काळजी': 1, 'नाही': 1,
  },
  'risk_factors': {
    'nicu': 5, 'family history': 5, 'low birth weight': 5, 'cmv': 5, 'high risk': 5, 'risk*': 4, 'what causes': 4,
    'premature': 4, 'preterm': 4, 'meningitis': 4, 'cause*': 3, 'rubella': 3, 'low weight': 3, 'born early': 3,
    'genetic': 3, 'hereditary': 3, 'why deaf': 3, 'reason*': 2,
    'जोखिम': 4, 'कारण': 3, 'समय से पहले': 3, 'कम वजन': 3, 'आनुवंशिक': 3, 'खतरा': 2, 'परिवार में': 2,
    'ಅವಧಿಪೂರ್ವ*': 4, 'ಕಾರಣ*': 3, 'ಕಡಿಮೆ ತೂಕ*': 3, 'ಆನುವಂಶಿಕ*': 3, 'ಅಪಾಯ*': 2, 'ಕುಟುಂಬದಲ್ಲಿ': 2,
    'अकाली': 4, 'धोका': 3, 'कारण*': 3, 'कमी वजन*': 3, 'अनुवंशिक*': 3, 'कुटुंबात': 2,
  },
  'ear_care': {
    'ear care': 5, 'earwax': 5, 'ear wax': 5, 'wax': 4, 'cotton bud*': 4, 'earbud*': 4, 'q tip*': 4, 'clean*': 3,
    'put in ear': 3, 'oil': 2, 'buds': 2, 'protect': 2, 'care': 1, 'ear': 1, 'ears': 1,
    'कान* की देखभाल': 5, 'कान* की सफाई': 5, 'मैल': 4, 'ईयरबड': 4, 'साफ': 3, 'सफाई': 3, 'तेल': 2, 'देखभाल': 1,
    'कान': 1, 'kaan': 1,
    'ಕಿವಿ* ಆರೈಕೆ': 5, 'ಗುಗ್ಗೆ*': 4, 'ಇಯರ್‌ಬಡ್*': 4, 'ಸ್ವಚ್ಛ*': 3, 'ಎಣ್ಣೆ*': 2, 'ಆರೈಕೆ*': 1, 'ಕಿವಿ*': 1,
    'कान* काळजी': 5, 'मळ': 4, 'इअरबड*': 4, 'स्वच्छ*': 3, 'तेल*': 2, 'काळजी': 1, 'कान*': 1,
  },
  'newborn_care': {
    'newborn care': 5, 'umbilical': 5, 'kangaroo': 5, 'skin to skin': 5, 'cord': 4, 'navel': 4, 'belly button': 4,
    'keep warm': 4, 'cold hands': 4, 'cold feet': 4, 'feels cold': 4, 'baby care': 4, 'bath*': 3, 'warm': 2,
    'take care': 2, 'wash hands': 2, 'hand wash*': 2,
    'नवजात की देखभाल': 5, 'कंगारू': 5, 'बच्चे की देखभाल': 4, 'नाल': 4, 'नाभि': 4, 'गर्म रख*': 4, 'नहला*': 3, 'स्नान': 3, 'ठंड': 2,
    'ನವಜಾತ ಶಿಶುವಿನ ಆರೈಕೆ': 5, 'ಹೊಕ್ಕುಳ*': 5, 'ಮಗುವಿನ ಆರೈಕೆ': 4, 'ಕಾಂಗರೂ*': 5, 'ಬೆಚ್ಚಗೆ': 4, 'ಸ್ನಾನ*': 3, 'ಚಳಿ*': 2,
    'कांगारू': 5, 'बाळाची काळजी': 4, 'नाळ': 4, 'बेंबी': 4, 'उबदार': 4, 'अंघोळ*': 3, 'ऊब': 3, 'थंडी': 2,
  },
  'feeding': {
    'breastfeed*': 5, 'breast feed*': 5, 'breast milk': 5, 'give water': 4, 'feeding': 3, 'feed': 3, 'bottle*': 3,
    'formula': 3, 'honey': 3, 'breast': 3, 'burp*': 3, 'milk': 2, 'water': 2, 'lying down': 2,
    'स्तनपान': 5, 'मां का दूध': 5, 'दूध पिला*': 4, 'पानी पिला*': 4, 'बोतल': 3, 'शहद': 3, 'घुट्टी': 3, 'दूध': 2, 'पानी': 2,
    'ಸ್ತನ್ಯಪಾನ*': 5, 'ಎದೆಹಾಲು*': 5, 'ತಾಯಿಯ ಹಾಲು': 5, 'ಹಾಲು ಕುಡಿಸ*': 4, 'ಬಾಟಲ*': 3, 'ಜೇನು*': 3, 'ಹಾಲು*': 2,
    'ನೀರು': 2,
    'स्तनपान*': 5, 'आईचे दूध': 5, 'दूध पाज*': 4, 'बाटली*': 3, 'मध': 3, 'दूध*': 2, 'पाणी': 2,
  },
  'vaccines': {
    'vaccin*': 5, 'immuni*': 5, 'bcg': 5, 'tika': 5, 'teeka': 5, 'measles': 4, 'polio': 4, 'injection*': 2,
    'shot*': 1,
    'टीके': 5, 'टीकाकरण': 5, 'टीका': 4, 'खसरा': 4, 'पोलियो': 4, 'इंजेक्शन*': 2,
    'ಲಸಿಕೆ*': 5, 'ದಡಾರ*': 4, 'ಪೋಲಿಯೊ*': 4, 'ಚುಚ್ಚುಮದ್ದು*': 3,
    'लस': 5, 'लसी*': 5, 'लसीकरण': 5, 'गोवर*': 4,
  },
  'noise': {
    'firecracker*': 5, 'noise': 4, 'noisy': 4, 'loud sound*': 4, 'crackers': 4, 'loud': 3, 'speaker*': 3, 'dj': 3,
    'earphone*': 3, 'headphone*': 3, 'volume': 3, 'music': 2, 'tv': 1,
    'पटाख*': 5, 'शोर': 4, 'तेज आवाज': 4, 'लाउडस्पीकर': 3, 'ईयरफोन': 3, 'डीजे': 3, 'टीवी': 1,
    'ಪಟಾಕಿ*': 5, 'ಸದ್ದು*': 4, 'ಜೋರಾದ': 3, 'ಜೋರು': 3, 'ಧ್ವನಿವರ್ಧಕ*': 3, 'ಇಯರ್‌ಫೋನ್*': 3, 'ಡಿಜೆ': 3,
    'फटाक*': 5, 'गोंगाट*': 4, 'मोठा आवाज': 4, 'मोठ्या आवाज*': 4, 'लाऊडस्पीकर*': 3, 'इअरफोन*': 3,
  },
  'app_help': {
    'baalshravya': 5, 'app': 4, 'application': 4, 'how to use': 4, 'add baby': 4, 'add child': 4,
    'without internet': 4, 'login': 3, 'log in': 3, 'sign in': 3, 'offline': 3, 'internet': 3, 'reminder*': 3,
    'notification*': 3, 'pdf': 3, 'register*': 2, 'download': 2, 'language': 2, 'use': 1, 'report*': 1,
    'बालश्रव्य': 5, 'ऐप': 4, 'एप': 4, 'एप्लिकेशन': 4, 'इंटरनेट': 3, 'रिमाइंडर': 3, 'उपयोग': 2, 'इस्तेमाल': 2,
    'भाषा': 2, 'रिपोर्ट': 1,
    'ಬಾಲಶ್ರವ್ಯ*': 5, 'ಆ್ಯಪ್*': 4, 'ಆಪ್*': 4, 'ಅಪ್ಲಿಕೇಶನ್*': 4, 'ಇಂಟರ್ನೆಟ್*': 3, 'ಜ್ಞಾಪನೆ*': 3, 'ಬಳಕೆ*': 2,
    'ಬಳಸ*': 2, 'ಭಾಷೆ*': 2, 'ವರದಿ*': 1,
    'अॅप*': 4, 'इंटरनेट*': 3, 'वापर*': 2, 'आठवण*': 2, 'भाषा*': 2, 'अहवाल*': 1,
  },
};

/// Words that show a question is about a baby or health. With one of these,
/// weaker keywords count, and a question we have no answer for gets "ask your
/// ASHA worker or a doctor" instead of "I can only answer…".
const chatDomainWords = <String>[
  'baby', 'babies', 'infant*', 'newborn*', 'neonat*', 'child', 'children', 'kid', 'kids', 'son', 'daughter',
  'toddler*', 'doctor*', 'dr', 'hospital*', 'nurse', 'asha', 'anm', 'phc', 'health*', 'sick', 'ill', 'illness',
  'medicine*', 'medical', 'clinic*', 'disease*', 'vomit*', 'cough*', 'rash', 'hearing', 'hear', 'ear', 'ears',
  'deaf*', 'speech', 'pregnan*', 'mother', 'screening', 'paediatric*', 'pediatric*', 'treatment', 'test', 'tests',
  'testing', 'tested', 'checkup', 'check up', 'report', 'reports',
  'bachcha', 'baccha', 'bacha', 'bache', 'bachhe', 'bacche', 'bachche', 'bacchon', 'bachon', 'shishu',
  'बच्च*', 'बच्ची', 'शिशु*', 'बेबी', 'नवजात', 'डॉक्टर*', 'डाक्टर*', 'अस्पताल*', 'दवा*', 'बीमार*', 'स्वास्थ्य',
  'सेहत', 'इलाज', 'खांसी', 'उल्टी', 'दस्त', 'कान', 'कानों', 'सुन', 'सुनना', 'सुनने', 'सुनता', 'सुनती', 'सुनते',
  'सुनाई', 'गर्भ*', 'श्रवण*', 'हियरिंग', 'बहर*',
  'स्क्रीनिंग', 'आशा', 'मां', 'बेटा', 'बेटी', 'जांच', 'टेस्ट', 'रिपोर्ट',
  'ಮಗು*', 'ಮಗುವ*', 'ಶಿಶು*', 'ಮಕ್ಕಳ*', 'ವೈದ್ಯ*', 'ಡಾಕ್ಟರ್*', 'ಆಸ್ಪತ್ರೆ*', 'ಔಷಧ*', 'ಆರೋಗ್ಯ*', 'ಕಾಯಿಲೆ*', 'ಕೆಮ್ಮು*',
  'ವಾಂತಿ*', 'ಭೇದಿ*', 'ಕಿವಿ*', 'ಶ್ರವಣ*', 'ಗರ್ಭ*', 'ಕಿವುಡ*', 'ಸ್ಕ್ರೀನಿಂಗ್*', 'ಆಶಾ', 'ತಾಯಿ*', 'ಬಾಣಂತಿ*', 'ತಪಾಸಣೆ*',
  'ಪರೀಕ್ಷೆ*', 'ವರದಿ*',
  'बाळ*', 'बालक*', 'मूल', 'मुलगा', 'मुलगी', 'मुले', 'मुलं', 'मुलाल*', 'मुलाच*', 'मुलांन*', 'मुलांच*', 'रुग्णालय*',
  'दवाखान*', 'औषध*', 'आजार*', 'आरोग्य*', 'खोकला*', 'उलटी*', 'जुलाब*', 'ऐकणे', 'ऐकणं', 'ऐकत', 'ऐकू', 'ऐकायला',
  'ऐकण्या*', 'ऐकते', 'ऐकतो', 'बहिर*', 'कानात', 'कानाल*',
  'कानाच*', 'कानांच*', 'कानातून', 'तपासणी*', 'चाचणी*', 'अहवाल*',
];

/// Words that show a question is about something else. They stop weaker
/// keywords from answering ("how to pass the exam" is not a Pass result),
/// unless the question also has a baby or health word.
const chatOffTopicWords = <String>[
  'exam*', 'cricket', 'football', 'ipl', 'match', 'movie*', 'film*', 'song*', 'lyrics', 'actor*', 'actress*',
  'weather', 'rain', 'politic*', 'election*', 'minister', 'president', 'capital', 'country', 'code', 'coding',
  'python', 'javascript', 'java', 'program*', 'computer', 'laptop', 'price', 'loan', 'bank*', 'stock*',
  'share market', 'bitcoin', 'crypto*', 'game*', 'joke*', 'poem*', 'story', 'recipe*', 'cook*', 'car', 'cars',
  'bike', 'train', 'flight*', 'ticket*', 'hotel*', 'shopping', 'salary', 'job', 'jobs', 'love', 'girlfriend',
  'boyfriend', 'news', 'essay', 'homework', 'math*', 'translate', 'shirt', 'dress', 'fashion',
  'परीक्षा', 'क्रिकेट', 'फिल्म', 'गाना', 'गाने', 'मौसम', 'बारिश', 'चुनाव', 'राजनीति', 'प्रधानमंत्री', 'मंत्री',
  'नौकरी', 'कीमत', 'दाम', 'लोन', 'बैंक', 'शेयर', 'पैसे', 'पैसा', 'रेसिपी', 'गेम', 'चुटकुला', 'कविता', 'कहानी',
  'ट्रेन', 'टिकट', 'होटल', 'प्यार',
  'ಸಿನಿಮಾ*', 'ಚಲನಚಿತ್ರ*', 'ಕ್ರಿಕೆಟ್*', 'ಹವಾಮಾನ*', 'ಮಳೆ*', 'ಚುನಾವಣೆ*', 'ರಾಜಕೀಯ*', 'ಮುಖ್ಯಮಂತ್ರಿ*', 'ಪ್ರಧಾನಿ*',
  'ಉದ್ಯೋಗ*', 'ಸಾಲ', 'ಬ್ಯಾಂಕ್*', 'ಬೆಲೆ*', 'ಅಡುಗೆ*', 'ಆಟ', 'ಜೋಕ್*', 'ಕವನ*', 'ಕಥೆ*', 'ರೈಲು*', 'ಟಿಕೆಟ್*', 'ಹೋಟೆಲ್*',
  'ಹಣ', 'ಪ್ರೀತಿ*',
  'चित्रपट*', 'सिनेमा', 'गाणे', 'गाणं', 'हवामान', 'पाऊस', 'निवडणूक*', 'राजकारण*', 'मुख्यमंत्री', 'पंतप्रधान',
  'नोकरी', 'कर्ज', 'बँक*', 'किंमत', 'स्वयंपाक*', 'खेळ*', 'विनोद', 'गोष्ट*', 'रेल्वे', 'तिकीट*', 'हॉटेल*',
  'प्रेम',
];

/// Small talk: a message made only of these words gets a friendly reply.
const chatGreetingWords = <String>{
  'hi', 'hii', 'hiii', 'hello', 'helo', 'hey', 'hlo', 'namaste', 'namaskar', 'namaskara', 'good', 'morning',
  'afternoon', 'evening', 'night', 'नमस्ते', 'नमस्कार', 'हैलो', 'हेलो', 'हॅलो', 'हाय', 'सुप्रभात', 'शुभ', 'प्रभात',
  'ನಮಸ್ಕಾರ', 'ನಮಸ್ತೆ', 'ಹಲೋ', 'ಹಾಯ್', 'ಶುಭೋದಯ',
  // Words that often come with a greeting.
  'how', 'are', 'you', 'u', 'r', 'ok', 'okay', 'fine', 'sir', 'madam', 'mam', 'maam', 'ji', 'bot', 'doctor',
  'assistant', 'there', 'very', 'much', 'so', 'a', 'lot', 'and', 'kaise', 'ho', 'aap', 'help', 'me', 'please', 'pls',
  'plz', 'yes', 'no',
  'कैसे', 'हो', 'आप', 'हैं', 'है', 'जी', 'ठीक', 'अच्छा', 'बहुत', 'मदद', 'हां', 'नहीं', 'कसे', 'आहात', 'आहे', 'खूप',
  'बरं', 'मदत', 'होय', 'नाही',
  'ಹೇಗಿದ್ದೀರಿ', 'ಹೇಗಿದ್ದೀರ', 'ಸರಿ', 'ತುಂಬಾ', 'ಚೆನ್ನಾಗಿ', 'ಸರ್', 'ಮೇಡಂ', 'ಸಹಾಯ', 'ಹೌದು', 'ಇಲ್ಲ',
};

const chatThanksWords = <String>{
  'thanks', 'thank', 'thankyou', 'thx', 'thnx', 'ty', 'tq', 'dhanyavad', 'dhanyawad', 'shukriya',
  'धन्यवाद', 'शुक्रिया', 'थैंक्यू', 'थँक्यू', 'आभार', 'आभारी', 'ಧನ್ಯವಾದ', 'ಧನ್ಯವಾದಗಳು',
};

/// Shown when nothing better fits.
const chatStarterTopics = <String>['screening_how', 'milestones', 'danger_signs'];
