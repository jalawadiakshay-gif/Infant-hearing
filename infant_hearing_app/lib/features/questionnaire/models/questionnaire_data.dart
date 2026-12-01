// ─────────────────────────────────────────────────────────────────────────────
// features/questionnaire/models/questionnaire_data.dart
// ─────────────────────────────────────────────────────────────────────────────

import 'questionnaire_models.dart';

class QuestionnaireData {
  static List<QuestionnaireSection> getSections({int babyAgeMonths = 0}) {
    return [
      _section0(),
      _section1(),
      _section2(babyAgeMonths),
      _section3(),
      _section4(),
      _section5(),
    ];
  }

  // ── Section 0: Basic Infant Info ────────────────────────────────────────────
  static QuestionnaireSection _section0() => const QuestionnaireSection(
        index: 0,
        title: {
          'en': 'Basic Information',
          'hi': 'मूलभूत जानकारी',
          'kn': 'ಮೂಲ ಮಾಹಿತಿ',
          'mr': 'मूलभूत माहिती',
        },
        subtitle: {
          'en': 'Confirm your baby\'s key details before we begin.',
          'hi': 'शुरू करने से पहले अपने बच्चे के मुख्य विवरणों की पुष्टि करें।',
          'kn': 'ಪ್ರಾರಂಭಿಸುವ ಮೊದಲು ನಿಮ್ಮ ಮಗುವಿನ ಪ್ರಮುಖ ವಿವರಗಳನ್ನು ಖಚಿತಪಡಿಸಿ.',
          'mr': 'सुरू करण्यापूर्वी तुमच्या बाळाच्या महत्त्वाच्या तपशीलांची पुष्टी करा.',
        },
        questions: [
          Question(
            id: 's0_q4',
            text: {
              'en': 'Was your baby born prematurely (before 37 weeks of pregnancy)?',
              'hi': 'क्या आपका शिशु समय से पहले (गर्भावस्था के 37 सप्ताह से पहले) पैदा हुआ था?',
              'kn': 'ನಿಮ್ಮ ಮಗು ಅವಧಿಗೆ ಮುನ್ನ (ಗರ್ಭಧಾರಣೆಯ 37 ವಾರಗಳ ಮೊದಲು) ಜನಿಸಿತೇ?',
              'mr': 'तुमच्या बाळाचा जन्म वेळेआधी (गर्भधारणेच्या ३७ आठवड्यांपूर्वी) झाला होता का?',
            },
          ),
          Question(
            id: 's0_q2',
            reverseScored: true,
            text: {
              'en': 'Did the baby have a normal birth weight (≥2.5 kg)?',
              'hi': 'क्या बच्चे का जन्म वजन सामान्य (≥2.5 kg) था?',
              'kn': 'ಮಗುವಿನ ಜನ್ಮ ತೂಕ ಸಾಮಾನ್ಯ (≥2.5 kg) ಇತ್ತೇ?',
              'mr': 'जन्माच्या वेळी बाळाचे वजन सामान्य (≥२.५ किलो) होते का?',
            },
          ),
          Question(
            id: 's0_q3',
            reverseScored: true,
            text: {
              'en': 'Was the delivery without major complications?',
              'hi': 'क्या प्रसव बिना किसी बड़ी जटिलता के हुआ?',
              'kn': 'ಹೆರಿಗೆ ದೊಡ್ಡ ತೊಂದರೆಗಳಿಲ್ಲದೆ ಆಯಿತೇ?',
              'mr': 'प्रसूती कोणत्याही मोठ्या गुंतागुंतीशिवाय झाली का?',
            },
          ),
        ],
      );

  // ── Section 1: High-Risk Medical Factors ────────────────────────────────────
  static QuestionnaireSection _section1() => const QuestionnaireSection(
        index: 1,
        title: {
          'en': 'High-Risk Medical Factors',
          'hi': 'उच्च-जोखिम वाले चिकित्सा कारक',
          'kn': 'ಹೆಚ್ಚಿನ ಅಪಾಯದ ವೈದ್ಯಕೀಯ ಅಂಶಗಳು',
          'mr': 'उच्च-धोक्याचे वैद्यकीय घटक',
        },
        subtitle: {
          'en': 'These clinical factors are linked to a higher risk of hearing loss.',
          'hi': 'ये नैदानिक ​​कारक सुनने की शक्ति कम होने के उच्च जोखिम से जुड़े हैं।',
          'kn': 'ಈ ವೈದ್ಯಕೀಯ ಅಂಶಗಳು ಶ್ರವಣ ನಷ್ಟದ ಹೆಚ್ಚಿನ ಅಪಾಯಕ್ಕೆ ಸಂಬಂಧಿಸಿವೆ.',
          'mr': 'हे क्लिनिकल घटक श्रवणदोषाच्या उच्च जोखमीशी संबंधित आहेत.',
        },
        questions: [
          Question(
            id: 's1_q1',
            text: {
              'en': 'Does anyone in your family have permanent hearing loss that started during childhood?',
              'hi': 'क्या आपके परिवार में किसी को बचपन से शुरू हुई स्थायी सुनने की कमी (बहरापन) है?',
              'kn': 'ನಿಮ್ಮ ಕುಟುಂಬದಲ್ಲಿ ಯಾರಿಗಾದರೂ ಬಾಲ್ಯದಲ್ಲೇ ಶುರುವಾದ ಶಾಶ್ವತ ಶ್ರವಣ ದೋಷ (ಕಿವುಡುತನ) ಇದೆಯೇ?',
              'mr': 'तुमच्या कुटुंबात कोणाला बालपणापासून सुरू झालेला कायमचा श्रवणदोष (बहिरेपणा) आहे का?',
            },
          ),
          Question(
            id: 's1_q4',
            text: {
              'en': 'Did the mother have any serious infections during pregnancy, such as rubella or CMV?',
              'hi': 'क्या गर्भावस्था के दौरान माँ को कोई गंभीर संक्रमण हुआ था, जैसे रूबेला या CMV?',
              'kn': 'ಗರ್ಭಾವಸ್ಥೆಯಲ್ಲಿ ತಾಯಿಗೆ ರುಬೆಲ್ಲಾ ಅಥವಾ CMV ಯಂತಹ ಯಾವುದೇ ಗಂಭೀರ ಸೋಂಕು ಆಗಿತ್ತೇ?',
              'mr': 'गर्भधारणेदरम्यान आईला रुबेला किंवा CMV सारखा कोणताही गंभीर संसर्ग झाला होता का?',
            },
          ),
          Question(
            id: 's1_q2',
            text: {
              'en': 'Was your baby admitted to a special newborn care unit (NICU) for more than 5 days?',
              'hi': 'क्या आपके शिशु को 5 दिन से ज़्यादा समय तक नवजात शिशुओं की विशेष देखभाल इकाई (NICU) में भर्ती रखा गया था?',
              'kn': 'ನಿಮ್ಮ ಮಗುವನ್ನು 5 ದಿನಗಳಿಗಿಂತ ಹೆಚ್ಚು ಕಾಲ ನವಜಾತ ಶಿಶುಗಳ ವಿಶೇಷ ಆರೈಕೆ ಘಟಕದಲ್ಲಿ (NICU) ದಾಖಲಿಸಲಾಗಿತ್ತೇ?',
              'mr': 'तुमच्या बाळाला ५ दिवसांपेक्षा जास्त काळ नवजात बाळांच्या विशेष काळजी कक्षात (NICU) दाखल केले होते का?',
            },
          ),
          Question(
            id: 's1_q5',
            text: {
              'en': 'Did your baby have severe jaundice (yellowing of the skin or eyes) that required a blood exchange procedure?',
              'hi': 'क्या आपके शिशु को इतना गंभीर पीलिया (त्वचा या आँखों का पीला पड़ना) हुआ था कि खून बदलने (ब्लड एक्सचेंज) की प्रक्रिया करनी पड़ी?',
              'kn': 'ನಿಮ್ಮ ಮಗುವಿಗೆ ರಕ್ತ ಬದಲಾವಣೆ ಚಿಕಿತ್ಸೆ ಬೇಕಾಗುವಷ್ಟು ತೀವ್ರ ಕಾಮಾಲೆ (ಚರ್ಮ ಅಥವಾ ಕಣ್ಣು ಹಳದಿಯಾಗುವುದು) ಆಗಿತ್ತೇ?',
              'mr': 'तुमच्या बाळाला रक्त बदलण्याची (ब्लड एक्सचेंज) प्रक्रिया करावी लागेल इतकी तीव्र कावीळ (त्वचा किंवा डोळे पिवळे होणे) झाली होती का?',
            },
          ),
          Question(
            id: 's1_q6',
            text: {
              'en': 'Does your baby have any birth defects affecting the ears, face, or head?',
              'hi': 'क्या आपके शिशु में कान, चेहरे या सिर से जुड़ा कोई जन्मजात दोष है?',
              'kn': 'ನಿಮ್ಮ ಮಗುವಿಗೆ ಕಿವಿ, ಮುಖ ಅಥವಾ ತಲೆಗೆ ಸಂಬಂಧಿಸಿದ ಯಾವುದೇ ಜನ್ಮಜಾತ ದೋಷ ಇದೆಯೇ?',
              'mr': 'तुमच्या बाळाला कान, चेहरा किंवा डोके यांच्याशी संबंधित कोणताही जन्मजात दोष आहे का?',
            },
          ),
          Question(
            id: 's1_q9',
            text: {
              'en': 'Has your baby been diagnosed with a genetic condition that may affect hearing?',
              'hi': 'क्या डॉक्टर ने बताया है कि आपके शिशु को कोई ऐसी आनुवंशिक (जेनेटिक) बीमारी है जो सुनने पर असर डाल सकती है?',
              'kn': 'ಶ್ರವಣದ ಮೇಲೆ ಪರಿಣಾಮ ಬೀರಬಹುದಾದ ಯಾವುದೇ ಆನುವಂಶಿಕ (ಜೆನೆಟಿಕ್) ಸ್ಥಿತಿ ನಿಮ್ಮ ಮಗುವಿಗೆ ಇದೆ ಎಂದು ವೈದ್ಯರು ಹೇಳಿದ್ದಾರೆಯೇ?',
              'mr': 'तुमच्या बाळाला ऐकण्यावर परिणाम करू शकणारा एखादा आनुवंशिक (जेनेटिक) आजार असल्याचे डॉक्टरांनी सांगितले आहे का?',
            },
          ),
          Question(
            id: 's1_q7',
            text: {
              'en': 'Has your baby ever had meningitis, a serious infection around the brain?',
              'hi': 'क्या आपके शिशु को कभी मेनिनजाइटिस (दिमाग़ के आसपास का गंभीर संक्रमण) हुआ है?',
              'kn': 'ನಿಮ್ಮ ಮಗುವಿಗೆ ಎಂದಾದರೂ ಮೆನಿಂಜೈಟಿಸ್ (ಮೆದುಳಿನ ಸುತ್ತಲಿನ ಗಂಭೀರ ಸೋಂಕು) ಆಗಿದೆಯೇ?',
              'mr': 'तुमच्या बाळाला कधी मेनिंजायटिस (मेंदूभोवतीचा गंभीर संसर्ग) झाला आहे का?',
            },
          ),
          Question(
            id: 's1_q11',
            text: {
              'en': 'Has your baby ever suffered a serious head injury or skull fracture?',
              'hi': 'क्या आपके शिशु को कभी सिर में गंभीर चोट लगी है या खोपड़ी की हड्डी टूटी है?',
              'kn': 'ನಿಮ್ಮ ಮಗುವಿಗೆ ಎಂದಾದರೂ ತಲೆಗೆ ಗಂಭೀರ ಪೆಟ್ಟು ಅಥವಾ ತಲೆಬುರುಡೆಯ ಮೂಳೆ ಮುರಿತ ಆಗಿದೆಯೇ?',
              'mr': 'तुमच्या बाळाला कधी डोक्याला गंभीर मार लागला आहे किंवा कवटीचे हाड मोडले आहे का?',
            },
          ),
          Question(
            id: 's1_q12',
            text: {
              'en': 'Has your baby had repeated ear infections or fluid buildup in the ears?',
              'hi': 'क्या आपके शिशु को बार-बार कान में संक्रमण हुआ है या कान में पानी (द्रव) भरा रहा है?',
              'kn': 'ನಿಮ್ಮ ಮಗುವಿಗೆ ಪದೇ ಪದೇ ಕಿವಿ ಸೋಂಕು ಅಥವಾ ಕಿವಿಯಲ್ಲಿ ದ್ರವ ತುಂಬಿಕೊಳ್ಳುವುದು ಆಗಿದೆಯೇ?',
              'mr': 'तुमच्या बाळाला वारंवार कानाचा संसर्ग झाला आहे किंवा कानात पाणी (द्रव) साचले आहे का?',
            },
          ),
          Question(
            id: 's1_q3',
            text: {
              'en': 'Was the baby exposed to ototoxic medications (e.g., gentamicin, furosemide)?',
              'hi': 'क्या बच्चे को कर्णविषाक्त दवाएं (जैसे जेंटामाइसिन) दी गई थीं?',
              'kn': 'ಮಗುವಿಗೆ ಕಿವಿಗೆ ಹಾನಿಕರ ಔಷಧಗಳು (ಉದಾ: ಜೆಂಟಾಮೈಸಿನ್) ಕೊಡಲಾಗಿತ್ತೇ?',
              'mr': 'बाळाला कानासाठी घातक औषधे (उदा. जेंटामायसिन) देण्यात आली होती का?',
            },
          ),
          Question(
            id: 's1_q8',
            text: {
              'en': 'Was the baby on a ventilator (mechanical ventilation) for more than 5 days?',
              'hi': 'क्या बच्चे को 5 दिन से अधिक वेंटिलेटर पर रखा गया था?',
              'kn': 'ಮಗುವನ್ನು 5 ದಿನಗಳಿಗಿಂತ ಹೆಚ್ಚು ವೆಂಟಿಲೇಟರ್ ಮೇಲೆ ಇಡಲಾಗಿತ್ತೇ?',
              'mr': 'बाळाला ५ दिवसांपेक्षा जास्त काळ व्हेंटिलेटरवर ठेवले होते का?',
            },
          ),
          Question(
            id: 's1_q10',
            text: {
              'en': 'Was there significant birth asphyxia (low Apgar score, lack of oxygen at birth)?',
              'hi': 'क्या जन्म के समय ऑक्सीजन की कमी (बर्थ एस्फिक्सिया) हुई थी?',
              'kn': 'ಜನ್ಮದ ಸಮಯದಲ್ಲಿ ಆಮ್ಲಜನಕದ ಕೊರತೆ (ಬರ್ತ್ ಅಸ್ಫಿಕ್ಸಿಯಾ) ಆಗಿತ್ತೇ?',
              'mr': 'जन्माच्या वेळी ऑक्सिजनची कमतरता (बर्थ एस्फिक्सिया) झाली होती का?',
            },
          ),
        ],
      );

  // ── Section 2: Auditory Behaviour (age-banded) ──────────────────────────────
  static QuestionnaireSection _section2(int ageMonths) {
    final allQuestions = <Question>[
      const Question(
        id: 's2_q1',
        reverseScored: true, // Yes = healthy hearing response
        minAgeMonths: 0,
        maxAgeMonths: 3,
        text: {
          'en': 'Does the baby startle or blink when there is a sudden loud sound?',
          'hi': 'क्या बच्चा अचानक तेज आवाज सुनकर चौंकता या पलकें झपकाता है?',
          'kn': 'ಇದ್ದಕ್ಕಿದ್ದಂತೆ ದೊಡ್ಡ ಶಬ್ದ ಕೇಳಿದಾಗ ಮಗು ಬೆಚ್ಚಿಬೀಳುತ್ತದೆ ಅಥವಾ ಕಣ್ಣು ಮಿಟುಕಿಸುತ್ತದೆಯೇ?',
          'mr': 'अचानक मोठा आवाज आल्यावर बाळ दचकते किंवा डोळे मिचकावते का?',
        },
      ),
      const Question(
        id: 's2_q2',
        reverseScored: true, // Yes = healthy hearing response
        minAgeMonths: 0,
        maxAgeMonths: 3,
        text: {
          'en': 'Does the baby seem to calm down or wake up in response to your voice?',
          'hi': 'क्या बच्चा आपकी आवाज सुनकर शांत होता है या जागता है?',
          'kn': 'ನಿಮ್ಮ ಧ್ವನಿ ಕೇಳಿ ಮಗು ಶಾಂತವಾಗುತ್ತದೆ ಅಥವಾ ಎಚ್ಚರಗೊಳ್ಳುತ್ತದೆಯೇ?',
          'mr': 'तुमचा आवाज ऐकल्यावर बाळ शांत होते किंवा जागे होते असे वाटते का?',
        },
      ),
      const Question(
        id: 's2_q3',
        reverseScored: true, // Yes = healthy hearing response
        minAgeMonths: 2,
        maxAgeMonths: 5,
        text: {
          'en': 'Does the baby smile or show a reaction when you speak to them?',
          'hi': 'क्या बच्चा आपसे बात करने पर मुस्कुराता है या प्रतिक्रिया देता है?',
          'kn': 'ನೀವು ಮಾತನಾಡಿದಾಗ ಮಗು ನಗುತ್ತದೆ ಅಥವಾ ಪ್ರತಿಕ್ರಿಯಿಸುತ್ತದೆಯೇ?',
          'mr': 'तुम्ही बाळाशी बोलता तेव्हा ते हसते किंवा काही प्रतिक्रिया देते का?',
        },
      ),
      const Question(
        id: 's2_q4',
        reverseScored: true, // Yes = healthy hearing response
        minAgeMonths: 2,
        maxAgeMonths: 5,
        text: {
          'en': 'Does the baby make cooing or gurgling sounds?',
          'hi': 'क्या बच्चा गुनगुनाने या बुदबुदाने जैसी आवाजें निकालता है?',
          'kn': 'ಮಗು ಗುರುಗುರು ಅಥವಾ ಕೊಕ್ಕರೆ ಶಬ್ದ ಮಾಡುತ್ತದೆಯೇ?',
          'mr': 'बाळ कुई-कुई किंवा गुळण्या केल्यासारखे आवाज काढते का?',
        },
      ),
      const Question(
        id: 's2_q5',
        reverseScored: true, // Yes = healthy hearing response
        minAgeMonths: 4,
        maxAgeMonths: 7,
        text: {
          'en': 'Does the baby turn their eyes or head toward a sound source?',
          'hi': 'क्या बच्चा आवाज की दिशा में आंखें या सिर घुमाता है?',
          'kn': 'ಮಗು ಶಬ್ದ ಬರುವ ದಿಕ್ಕಿಗೆ ಕಣ್ಣು ಅಥವಾ ತಲೆ ತಿರುಗಿಸುತ್ತದೆಯೇ?',
          'mr': 'बाळ डोळे किंवा डोके आवाजाच्या दिशेने वळवते का?',
        },
      ),
      const Question(
        id: 's2_q6',
        reverseScored: true, // Yes = healthy hearing response
        minAgeMonths: 4,
        maxAgeMonths: 7,
        text: {
          'en': 'Does the baby respond differently to happy versus angry voice tones?',
          'hi': 'क्या बच्चा खुश और गुस्से वाली आवाज के बीच फर्क करता है?',
          'kn': 'ಮಗು ಸಂತೋಷ ಮತ್ತು ಕೋಪದ ದನಿಗಳ ನಡುವೆ ವ್ಯತ್ಯಾಸ ತೋರಿಸುತ್ತದೆಯೇ?',
          'mr': 'आनंदी विरुद्ध रागीट आवाजाच्या सुरांना बाळ वेगळ्या प्रकारे प्रतिसाद देते का?',
        },
      ),
      const Question(
        id: 's2_q7',
        reverseScored: true, // Yes = healthy hearing response
        minAgeMonths: 6,
        maxAgeMonths: 9,
        text: {
          'en': 'Does the baby babble (e.g., "ba-ba", "da-da", "ma-ma")?',
          'hi': 'क्या बच्चा बड़बड़ाता है (जैसे "बा-बा", "मा-मा")?',
          'kn': 'ಮಗು ಬಡ್ಬಡಿಸುತ್ತದೆಯೇ (ಉದಾ: "ಬಾ-ಬಾ", "ಮಾ-ಮಾ")?',
          'mr': 'बाळ "बा-बा", "दा-दा", "मा-मा" असे बडबडते का?',
        },
      ),
      const Question(
        id: 's2_q8',
        reverseScored: true, // Yes = healthy hearing response
        minAgeMonths: 6,
        maxAgeMonths: 9,
        text: {
          'en': 'Does the baby respond to their own name when called?',
          'hi': 'क्या बच्चा अपना नाम बुलाने पर प्रतिक्रिया देता है?',
          'kn': 'ಮಗುವನ್ನು ಹೆಸರಿನಿಂದ ಕರೆದಾಗ ಪ್ರತಿಕ್ರಿಯಿಸುತ್ತದೆಯೇ?',
          'mr': 'बाळाला त्याच्या नावाने हाक मारल्यास ते प्रतिसाद देते का?',
        },
      ),
      const Question(
        id: 's2_q9',
        reverseScored: true, // Yes = healthy hearing response
        minAgeMonths: 9,
        maxAgeMonths: 12,
        text: {
          'en': 'Does the baby imitate sounds or words they hear from you?',
          'hi': 'क्या बच्चा आपसे सुनी आवाजें या शब्द दोहराता है?',
          'kn': 'ಮಗು ನಿಮ್ಮಿಂದ ಕೇಳಿದ ಶಬ್ದಗಳನ್ನು ಅಥವಾ ಪದಗಳನ್ನು ಅನುಕರಿಸುತ್ತದೆಯೇ?',
          'mr': 'बाळ तुम्ही काढलेले आवाज किंवा शब्दांचे अनुकरण करते का?',
        },
      ),
      const Question(
        id: 's2_q10',
        reverseScored: true, // Yes = healthy hearing response
        minAgeMonths: 9,
        maxAgeMonths: 12,
        text: {
          'en': 'Does the baby understand simple words like "no" or "bye-bye"?',
          'hi': 'क्या बच्चा "नहीं" या "बाय-बाय" जैसे सरल शब्द समझता है?',
          'kn': 'ಮಗು "ಬೇಡ" ಅಥವಾ "ಬಾಯ್-ಬಾಯ್" ಮುಂತಾದ ಸರಳ ಪದಗಳನ್ನು ಅರ್ಥ ಮಾಡಿಕೊಳ್ಳುತ್ತದೆಯೇ?',
          'mr': 'बाळाला "नाही" किंवा "बाय-बाय" यांसारखे सोपे शब्द समजतात का?',
        },
      ),
    ];

    final filtered = allQuestions.where((q) {
      if (q.minAgeMonths == null && q.maxAgeMonths == null) return true;
      final min = q.minAgeMonths ?? 0;
      final max = q.maxAgeMonths ?? 12;
      return ageMonths >= min && ageMonths <= max;
    }).toList();

    // The bands cover 0–12 months without gaps, so nothing matches only when
    // the child is older than the last band. Such toddlers get the oldest
    // band's questions — never the newborn ones.
    final List<Question> questions;
    if (filtered.isNotEmpty) {
      questions = filtered;
    } else {
      final oldest = allQuestions
          .map((q) => q.maxAgeMonths ?? 12)
          .reduce((a, b) => a > b ? a : b);
      questions = ageMonths > oldest
          ? allQuestions.where((q) => (q.maxAgeMonths ?? 12) == oldest).toList()
          : allQuestions.where((q) => (q.minAgeMonths ?? 0) == 0).toList();
    }

    return QuestionnaireSection(
      index: 2,
      title: {
        'en': 'Auditory Behaviour',
        'hi': 'श्रवण व्यवहार',
        'kn': 'ಶ್ರವಣ ವರ್ತನೆ',
        'mr': 'श्रवण वर्तणूक',
      },
      subtitle: {
        'en': 'Observe and answer based on your baby\'s recent responses to sound.',
        'hi': 'अपने बच्चे की आवाज के प्रति हालिया प्रतिक्रियाओं के आधार पर निरीक्षण करें और उत्तर दें।',
        'kn': 'ಶಬ್ದಕ್ಕೆ ನಿಮ್ಮ ಮಗುವಿನ ಇತ್ತೀಚಿನ ಪ್ರತಿಕ್ರಿಯೆಗಳ ಆಧಾರದ ಮೇಲೆ ಗಮನಿಸಿ ಮತ್ತು ಉತ್ತರಿಸಿ.',
        'mr': 'बाळाच्या आवाजाला मिळालेल्या अलीकडील प्रतिसादांच्या आधारावर निरीक्षण करा आणि उत्तरे द्या.',
      },
      questions: questions,
    );
  }

  // ── Section 3: Advanced Behavioral Indicators ───────────────────────────────
  static QuestionnaireSection _section3() => const QuestionnaireSection(
        index: 3,
        title: {
          'en': 'Advanced Behavioural Indicators',
          'hi': 'उन्नत व्यवहार संबंधी संकेतक',
          'kn': 'ಸುಧಾರಿತ ವರ್ತನೆಯ ಸೂಚಕಗಳು',
          'mr': 'प्रगत वर्तणूक निर्देशक',
        },
        subtitle: {
          'en': 'These patterns can indicate problems with auditory processing.',
          'hi': 'ये पैटर्न श्रवण प्रसंस्करण के साथ समस्याओं का संकेत दे सकते हैं।',
          'kn': 'ಈ ಮಾದರಿಗಳು ಶ್ರವಣ ಸಂಸ್ಕರಣೆಯ ಸಮಸ್ಯೆಗಳನ್ನು ಸೂಚಿಸಬಹುದು.',
          'mr': 'हे नमुने श्रवण प्रक्रियेतील समस्या दर्शवू शकतात.',
        },
        questions: [
          Question(
            id: 's3_q5',
            text: {
              'en': 'Does your baby seem not to respond to loud sounds?',
              'hi': 'क्या आपको लगता है कि आपका शिशु तेज़ आवाज़ों पर कोई प्रतिक्रिया नहीं देता?',
              'kn': 'ನಿಮ್ಮ ಮಗು ಜೋರಾದ ಶಬ್ದಗಳಿಗೆ ಪ್ರತಿಕ್ರಿಯಿಸುವುದಿಲ್ಲ ಎಂದು ನಿಮಗೆ ಅನಿಸುತ್ತದೆಯೇ?',
              'mr': 'तुमचे बाळ मोठ्या आवाजांना प्रतिसाद देत नाही असे तुम्हाला वाटते का?',
            },
          ),
          Question(
            id: 's3_q2',
            text: {
              'en': 'Does the baby fail to locate the source of a sound by turning their head?',
              'hi': 'क्या बच्चा सिर घुमाकर आवाज के स्रोत को पहचान पाने में असफल रहता है?',
              'kn': 'ಮಗು ತಲೆ ತಿರುಗಿಸಿ ಶಬ್ದದ ಮೂಲವನ್ನು ಗುರುತಿಸಲು ವಿಫಲವಾಗುತ್ತದೆಯೇ?',
              'mr': 'बाळ आपले डोके वळवून आवाजाचा स्रोत शोधण्यात अपयशी ठरते का?',
            },
          ),
          Question(
            id: 's3_q3',
            text: {
              'en': 'Is the baby\'s speech or sound production delayed compared to peers of the same age?',
              'hi': 'क्या बच्चे की बोलने की क्षमता या आवाज समवयस्कों की तुलना में देर से विकसित हो रही है?',
              'kn': 'ಅದೇ ವಯಸ್ಸಿನ ಮಕ್ಕಳಿಗೆ ಹೋಲಿಸಿದರೆ ಮಗುವಿನ ಮಾತು ಅಥವಾ ಶಬ್ದ ಉತ್ಪಾದನೆ ತಡವಾಗಿದೆಯೇ?',
              'mr': 'बाळाचे बोलणे किंवा आवाज काढणे त्याच वयाच्या इतर मुलांच्या तुलनेत उशिरा होत आहे का?',
            },
          ),
          Question(
            id: 's3_q4',
            text: {
              'en': 'Does the baby rely on visual cues (lip-reading, gestures) more than hearing?',
              'hi': 'क्या बच्चा सुनने से ज्यादा दृश्य संकेतों (होठों को पढ़ना, हाव-भाव) पर निर्भर करता है?',
              'kn': 'ಮಗು ಶ್ರವಣಕ್ಕಿಂತ ದೃಶ್ಯ ಸೂಚನೆಗಳಿಗೆ (ತುಟಿ ಓದುವುದು, ಸನ್ನೆಗಳು) ಹೆಚ್ಚು ಅವಲಂಬಿಸುತ್ತದೆಯೇ?',
              'mr': 'बाळ ऐकण्यापेक्षा दृश्य संकेतांवर (ओठ वाचणे, हावभाव) जास्त अवलंबून आहे का?',
            },
          ),
        ],
      );

  // ── Section 4: Parental Concerns ────────────────────────────────────────────
  static QuestionnaireSection _section4() => const QuestionnaireSection(
        index: 4,
        title: {
          'en': 'Parental Concerns',
          'hi': 'माता-पिता की चिंताएं',
          'kn': 'ಪೋಷಕರ ಕಳವಳಗಳು',
          'mr': 'पालकांच्या चिंता',
        },
        subtitle: {
          'en': 'Your observations as a parent are clinically valuable.',
          'hi': 'एक माता-पिता के रूप में आपके अवलोकन चिकित्सकीय रूप से मूल्यवान हैं।',
          'kn': 'ಪೋಷಕರಾಗಿ ನಿಮ್ಮ ಅವಲೋಕನಗಳು ವೈದ್ಯಕೀಯವಾಗಿ ಮೌಲ್ಯಯುತವಾಗಿವೆ.',
          'mr': 'पालक म्हणून तुमची निरीक्षणे वैद्यकीयदृष्ट्या मौल्यवान आहेत.',
        },
        questions: [
          Question(
            id: 's4_q1',
            text: {
              'en': 'Does your baby seem not to respond to your voice or familiar sounds as expected for their age?',
              'hi': 'क्या आपको लगता है कि आपका शिशु अपनी उम्र के हिसाब से आपकी आवाज़ या जानी-पहचानी आवाज़ों पर जैसी प्रतिक्रिया देनी चाहिए, वैसी नहीं देता?',
              'kn': 'ನಿಮ್ಮ ಮಗು ತನ್ನ ವಯಸ್ಸಿಗೆ ತಕ್ಕಂತೆ ನಿಮ್ಮ ಧ್ವನಿಗೆ ಅಥವಾ ಪರಿಚಿತ ಶಬ್ದಗಳಿಗೆ ಪ್ರತಿಕ್ರಿಯಿಸುವುದಿಲ್ಲ ಎಂದು ನಿಮಗೆ ಅನಿಸುತ್ತದೆಯೇ?',
              'mr': 'तुमचे बाळ त्याच्या वयानुसार अपेक्षित असल्याप्रमाणे तुमच्या आवाजाला किंवा ओळखीच्या आवाजांना प्रतिसाद देत नाही असे तुम्हाला वाटते का?',
            },
          ),
          Question(
            id: 's4_q5',
            text: {
              'en': 'Have you noticed that your baby has stopped responding to sounds they previously reacted to?',
              'hi': 'क्या आपने देखा है कि आपका शिशु जिन आवाज़ों पर पहले प्रतिक्रिया देता था, अब उन पर प्रतिक्रिया नहीं देता?',
              'kn': 'ನಿಮ್ಮ ಮಗು ಮೊದಲು ಪ್ರತಿಕ್ರಿಯಿಸುತ್ತಿದ್ದ ಶಬ್ದಗಳಿಗೆ ಈಗ ಪ್ರತಿಕ್ರಿಯಿಸುವುದನ್ನು ನಿಲ್ಲಿಸಿರುವುದನ್ನು ನೀವು ಗಮನಿಸಿದ್ದೀರಾ?',
              'mr': 'तुमचे बाळ पूर्वी ज्या आवाजांना प्रतिसाद देत होते, त्यांना आता प्रतिसाद देत नाही असे तुमच्या लक्षात आले आहे का?',
            },
          ),
          Question(
            id: 's4_q2',
            text: {
              'en': 'Have others (family, doctor) expressed concern about your baby\'s hearing?',
              'hi': 'क्या परिवार या डॉक्टर ने बच्चे की सुनने की क्षमता को लेकर चिंता जताई है?',
              'kn': 'ಕುಟುಂಬ ಅಥವಾ ವೈದ್ಯರು ಮಗುವಿನ ಶ್ರವಣದ ಬಗ್ಗೆ ಕಳವಳ ವ್ಯಕ್ತಪಡಿಸಿದ್ದಾರೆಯೇ?',
              'mr': 'इतरांनी (कुटुंब, डॉक्टर) तुमच्या बाळाच्या श्रवणक्षमतेबद्दल चिंता व्यक्त केली आहे का?',
            },
          ),
          Question(
            id: 's4_q3',
            text: {
              'en': 'Do you need to speak louder than usual to get a reaction from your baby?',
              'hi': 'क्या बच्चे से प्रतिक्रिया पाने के लिए आपको सामान्य से ज्यादा जोर से बोलना पड़ता है?',
              'kn': 'ಮಗುವಿನಿಂದ ಪ್ರತಿಕ್ರಿಯೆ ಪಡೆಯಲು ನೀವು ಸಾಮಾನ್ಯಕ್ಕಿಂತ ಜೋರಾಗಿ ಮಾತನಾಡಬೇಕಾಗುತ್ತದೆಯೇ?',
              'mr': 'बाळाकडून प्रतिसाद मिळवण्यासाठी तुम्हाला नेहमीपेक्षा मोठ्याने बोलावे लागते का?',
            },
          ),
          Question(
            id: 's4_q4',
            text: {
              'en': 'Has your baby been unusually quiet or less vocal than other babies of the same age?',
              'hi': 'क्या आपका बच्चा समान उम्र के अन्य बच्चों की तुलना में असामान्य रूप से शांत है?',
              'kn': 'ನಿಮ್ಮ ಮಗು ಅದೇ ವಯಸ್ಸಿನ ಇತರ ಮಕ್ಕಳಿಗಿಂತ ಅಸಾಮಾನ್ಯವಾಗಿ ಶಾಂತ ಅಥವಾ ಕಡಿಮೆ ಮಾತನಾಡುತ್ತಿದೆಯೇ?',
              'mr': 'तुमचे बाळ त्याच वयाच्या इतर बाळांच्या तुलनेत असामान्यपणे शांत किंवा कमी बोलके आहे का?',
            },
          ),
        ],
      );

  // ── Section 5: Screening History ────────────────────────────────────────────
  static QuestionnaireSection _section5() => const QuestionnaireSection(
        index: 5,
        title: {
          'en': 'Screening History',
          'hi': 'स्क्रीनिंग का इतिहास',
          'kn': 'ಸ್ಕ್ರೀನಿಂಗ್ ಇತಿಹಾಸ',
          'mr': 'तपासणीचा इतिहास',
        },
        subtitle: {
          'en': 'Previous newborn hearing screening results (if available).',
          'hi': 'पिछली नवजात श्रवण स्क्रीनिंग के परिणाम (यदि उपलब्ध हों)।',
          'kn': 'ಹಿಂದಿನ ನವಜಾತ ಶ್ರವಣ ಸ್ಕ್ರೀನಿಂಗ್ ಫಲಿತಾಂಶಗಳು (ಲಭ್ಯವಿದ್ದರೆ).',
          'mr': 'मागील नवजात श्रवण तपासणी निकाल (उपलब्ध असल्यास).',
        },
        questions: [
          Question(
            id: 's5_q1',
            text: {
              'en': 'Did the baby fail or receive an inconclusive OAE newborn hearing screen?',
              'hi': 'क्या बच्चे की नवजात OAE सुनवाई स्क्रीनिंग असफल या अनिश्चित रही?',
              'kn': 'ಮಗುವಿನ ನವಜಾತ OAE ಶ್ರವಣ ಪರೀಕ್ಷೆ ವಿಫಲ ಅಥವಾ ಅನಿಶ್ಚಿತ ಫಲಿತಾಂಶ ಬಂತೇ?',
              'mr': 'बाळाची नवजात OAE श्रवण तपासणी अयशस्वी किंवा अनिर्णित ठरली का?',
            },
          ),
          Question(
            id: 's5_q2',
            text: {
              'en': 'Was the baby ever referred for a formal hearing test (ABR/ASSR)?',
              'hi': 'क्या बच्चे को कभी औपचारिक सुनवाई जांच (ABR/ASSR) के लिए भेजा गया है?',
              'kn': 'ಮಗುವನ್ನು ಎಂದಾದರೂ ಔಪಚಾರಿಕ ಶ್ರವಣ ಪರೀಕ್ಷೆಗೆ (ABR/ASSR) ಕಳುಹಿಸಲಾಗಿದೆಯೇ?',
              'mr': 'बाळाला कधी औपचारिक श्रवण चाचणीसाठी (ABR/ASSR) पाठवले गेले आहे का?',
            },
          ),
          Question(
            id: 's5_q3',
            text: {
              'en': 'Was the result of any previous formal hearing test abnormal or inconclusive?',
              'hi': 'क्या पिछली किसी औपचारिक सुनवाई जांच का परिणाम असामान्य या अनिश्चित था?',
              'kn': 'ಯಾವುದೇ ಹಿಂದಿನ ಔಪಚಾರಿಕ ಶ್ರವಣ ಪರೀಕ್ಷೆಯ ಫಲಿತಾಂಶ ಅಸ್ವಾಭಾವಿಕ ಅಥವಾ ಅನಿಶ್ಚಿತ ಆಗಿತ್ತೇ?',
              'mr': 'मागील कोणत्याही औपचारिक श्रवण चाचणीचा निकाल असामान्य किंवा अनिर्णित होता का?',
            },
          ),
        ],
      );

  /// Questions that are no longer asked but appear in records saved by
  /// older versions, by section — kept so those records still show (and
  /// score) exactly what was asked. Never reuse these ids.
  ///   s0_q1 "born at term?" (Yes = healthy) → now s0_q4 "born prematurely?"
  ///   s3_q1 "unaware of sounds out of sight?" → now s3_q5 "not respond to loud sounds?"
  static const Map<int, List<Question>> retiredQuestions = {
    0: [
      Question(
        id: 's0_q1',
        reverseScored: true,
        text: {
          'en': 'Was the baby born at term (≥37 weeks gestational age)?',
          'hi': 'क्या बच्चा समय पर (≥37 सप्ताह) जन्मा था?',
          'kn': 'ಮಗು ಸಮಯಕ್ಕೆ (≥37 ವಾರ) ಜನಿಸಿದೆಯೇ?',
          'mr': 'बाळाचा जन्म वेळेवर (≥३७ आठवडे गर्भधारणेचे वय) झाला होता का?',
        },
      ),
    ],
    3: [
      Question(
        id: 's3_q1',
        text: {
          'en': 'Does the baby seem unaware of sounds not in their direct line of sight?',
          'hi': 'क्या बच्चा अपनी दृष्टि के बाहर की आवाजों से अनजान लगता है?',
          'kn': 'ಮಗು ತನ್ನ ದೃಷ್ಟಿಯ ಹೊರಗಿನ ಶಬ್ದಗಳ ಬಗ್ಗೆ ಅರಿವಿಲ್ಲದಂತೆ ಕಾಣುತ್ತದೆಯೇ?',
          'mr': 'बाळाच्या थेट नजरेत नसलेल्या आवाजांबाबत बाळ अनभिज्ञ वाटते का?',
        },
      ),
    ],
  };
}
