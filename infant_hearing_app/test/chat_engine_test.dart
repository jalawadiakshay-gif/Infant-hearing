import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/constants/app_language.dart';
import 'package:infant_hearing_app/features/chatbot/providers/chatbot_provider.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_engine.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_message.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_keywords.dart';
import 'package:infant_hearing_app/features/chatbot/services/chat_topics.dart';

const _langs = ['en', 'hi', 'kn', 'mr'];

void main() {
  final engine = ChatEngine();

  group('topic catalogue', () {
    test('every topic is complete in all four languages', () {
      for (final t in chatTopics) {
        for (final l in _langs) {
          expect(t.title[l]?.trim(), isNotEmpty, reason: '${t.id} title $l');
          expect(t.answer[l]?.trim(), isNotEmpty, reason: '${t.id} answer $l');
        }
        expect(t.related, isNotEmpty, reason: '${t.id} related');
        for (final r in t.related) {
          expect(engine.topic(r), isNotNull, reason: '${t.id} → $r');
          expect(r, isNot(t.id));
        }
      }
    });

    test('topic ids are unique', () {
      final ids = chatTopics.map((t) => t.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('fixed replies exist in all four languages', () {
      for (final key in ['greeting', 'thanks', 'outOfScope', 'unknown']) {
        for (final l in _langs) {
          expect(chatReplies[key]?[l]?.trim(), isNotEmpty, reason: '$key $l');
        }
      }
    });

    test('every topic is in exactly one group, and groups only list topics', () {
      final grouped = [for (final g in chatTopicGroups.values) ...g];
      expect(grouped.toSet().length, grouped.length, reason: 'a topic is in two groups');
      expect(grouped.toSet(), chatTopics.map((t) => t.id).toSet());
    });

    test('every topic has keywords; keywords only name topics', () {
      expect(chatTopicKeywords.keys.toSet(), chatTopics.map((t) => t.id).toSet());
    });

    test('keywords are valid and not repeated after spelling clean-up', () {
      for (final MapEntry(key: id, value: words) in chatTopicKeywords.entries) {
        final seen = <String>{};
        for (final MapEntry(key: raw, value: weight) in words.entries) {
          expect(weight, inInclusiveRange(1, 5), reason: '$id "$raw"');
          final norm = ChatEngine.normalize(raw.replaceAll('*', ''));
          expect(norm, isNotEmpty, reason: '$id "$raw"');
          expect(seen.add('$norm${raw.endsWith('*') ? '*' : ''}'), isTrue, reason: '$id: "$raw" repeats');
        }
      }
    });

    test('starter topics exist', () {
      for (final id in chatStarterTopics) {
        expect(engine.topic(id), isNotNull);
      }
    });

    test('group titles are translated (they are looked up by variable)', () {
      for (final l in _langs) {
        final arb = json.decode(File('lib/core/localization/l10n/app_$l.arb').readAsStringSync()) as Map<String, dynamic>;
        for (final key in chatTopicGroups.keys) {
          expect((arb[key] as String?)?.trim(), isNotEmpty, reason: '$key in $l');
        }
      }
    });
  });

  group('spelling clean-up', () {
    test('case, punctuation, nukta, chandrabindu, joiners and digits', () {
      expect(ChatEngine.normalize('What is OAE?!'), 'what is oae');
      expect(ChatEngine.normalize("Can't hear"), 'can t hear');
      expect(ChatEngine.normalize('ज़रूरी'), ChatEngine.normalize('जरूरी'));
      expect(ChatEngine.normalize('जाँच'), 'जांच');
      expect(ChatEngine.normalize('ಇಯರ್‌ಫೋನ್'), ChatEngine.normalize('ಇಯರ್ಫೋನ್'));
      expect(ChatEngine.normalize('१०८'), '108');
      expect(ChatEngine.normalize('೧೦೮'), '108');
      expect(ChatEngine.normalize('ॲप'), ChatEngine.normalize('अॅप'));
    });

    test('words match whole, not inside other words', () {
      // The old matcher found "ear" in "year", "pass" in "password", "chin" in "china".
      for (final q in ['Happy new year', 'I forgot my email password', 'What is the population of China']) {
        expect(engine.reply(q, 'en').kind, ChatReplyKind.outOfScope, reason: q);
      }
    });
  });

  group('answers questions about baby hearing and health', () {
    const cases = <String, String>{
      // English
      'What is OAE?': 'oae',
      'what is an ABR test': 'abr',
      'What is BERA': 'abr',
      'What is BOA?': 'boa',
      'Why is the camera recording my baby?': 'boa',
      'Why is newborn hearing screening important?': 'screening_why',
      "When should I get my baby's hearing tested?": 'screening_why',
      'How is the hearing test done?': 'screening_how',
      'What is screening?': 'screening_how',
      'What is the questionnaire?': 'questionnaire',
      'How many questions are there': 'questionnaire',
      'What does refer mean?': 'result_refer',
      'My baby got a refer result, what should I do?': 'result_refer',
      'My baby passed the hearing test': 'result_pass',
      'What does monitor mean?': 'result_monitor',
      'Where should I go for the hospital test?': 'hospital_visit',
      'How to book an appointment at JNMC': 'hospital_visit',
      'Can hearing loss be cured?': 'hearing_loss_help',
      'Does my baby need a hearing aid?': 'hearing_loss_help',
      'What are the hearing milestones?': 'milestones',
      'When do babies start talking?': 'milestones',
      'When should my baby talk?': 'milestones',
      'What can a 3 month old baby hear?': 'milestones',
      'When should my baby turn to sounds?': 'milestones',
      'When do babies turn towards sounds?': 'milestones',
      'At what age do babies respond to sounds?': 'milestones',
      'My baby does not turn to sounds': 'warning_signs',
      "My baby doesn't turn towards my voice": 'warning_signs',
      'My baby does not respond to sounds': 'warning_signs',
      'Is my baby deaf?': 'warning_signs',
      'Can my baby hear?': 'warning_signs',
      'How do I know if my baby can hear?': 'warning_signs',
      'What are the signs of hearing loss?': 'warning_signs',
      'What causes hearing loss in babies?': 'risk_factors',
      'Is a NICU stay a risk?': 'risk_factors',
      'My baby has fever': 'fever',
      'Baby has yellow eyes and skin': 'jaundice',
      "Pus coming out of my baby's ear": 'ear_infection',
      'Baby keeps pulling his ear and crying': 'ear_infection',
      "How do I clean my baby's ears?": 'ear_care',
      "Can I put oil in my baby's ear?": 'ear_care',
      'When is the next vaccine?': 'vaccines',
      'Can I give water to my newborn?': 'feeding',
      'Is honey safe for babies?': 'feeding',
      'How often should I breastfeed?': 'feeding',
      'Are firecrackers harmful for babies?': 'noise',
      'Is loud music bad for my baby?': 'noise',
      'How do I use this app?': 'app_help',
      'Does the app work without internet?': 'app_help',
      'My baby has cough and cold': 'cough_cold',
      'Is it normal for a baby to sneeze a lot?': 'cough_cold',
      'Baby has loose motions': 'diarrhoea',
      'How to take care of the umbilical cord': 'newborn_care',
      'When can I bathe my newborn?': 'newborn_care',
      'My baby has cold hands': 'newborn_care',
      'Is the test painful?': 'screening_how',
      'How long does the test take?': 'screening_how',
      'My son is 1 year old and not talking': 'warning_signs',
      "Baby's head is hot": 'fever',
      'How to download the report': 'app_help',
      // Hindi
      'OAE टेस्ट क्या है': 'oae',
      'सुनने की जांच क्यों जरूरी है': 'screening_why',
      'सुनने की जाँच कैसे होती है': 'screening_how',
      'प्रश्नावली में कितने सवाल हैं': 'questionnaire',
      'रेफर का मतलब क्या है': 'result_refer',
      'मेरे बच्चे का रिजल्ट पास आया': 'result_pass',
      'बच्चे को बुखार है': 'fever',
      'बच्चे को पीलिया है': 'jaundice',
      'कान से पानी आ रहा है': 'ear_infection',
      'बच्चे के कान में दर्द है': 'ear_infection',
      'बच्चे के कान कैसे साफ करें': 'ear_care',
      'टीके कब लगवाएं': 'vaccines',
      'बच्चा आवाज़ पर प्रतिक्रिया नहीं देता': 'warning_signs',
      'क्या मेरा बच्चा सुन सकता है': 'warning_signs',
      'बच्चा कब बोलना शुरू करता है': 'milestones',
      'बच्चा आवाज़ की ओर कब मुड़ता है': 'milestones',
      'बच्चा आवाज़ की ओर नहीं मुड़ता': 'warning_signs',
      'ಮಗು ಯಾವಾಗ ಶಬ್ದದ ಕಡೆ ತಿರುಗುತ್ತದೆ': 'milestones',
      'ಮಗು ಶಬ್ದದ ಕಡೆ ತಿರುಗುವುದಿಲ್ಲ': 'warning_signs',
      'सुनने की मशीन कहाँ मिलेगी': 'hearing_loss_help',
      'अस्पताल में अपॉइंटमेंट कैसे लें': 'hospital_visit',
      'बच्चे को खांसी और ज़ुकाम है': 'cough_cold',
      'बच्चे को दस्त हो रहे हैं': 'diarrhoea',
      'क्या बच्चे को पानी पिला सकते हैं': 'feeding',
      'नवजात की देखभाल कैसे करें': 'newborn_care',
      'पटाखों से बच्चे को नुकसान होता है क्या': 'noise',
      'ऐप कैसे इस्तेमाल करें': 'app_help',
      'जांच में दर्द होता है क्या': 'screening_how',
      'मेरा बच्चा 1 साल का है और बोलता नहीं': 'warning_signs',
      'पास में कौन सा अस्पताल है': 'hospital_visit',
      'ಪರೀಕ್ಷೆಯಲ್ಲಿ ನೋವಾಗುತ್ತದೆಯೇ': 'screening_how',
      'तपासणीत दुखते का': 'screening_how',
      'तपासणीचे टप्पे कोणते': 'screening_how',
      // Kannada
      'OAE ಪರೀಕ್ಷೆ ಎಂದರೇನು': 'oae',
      'ಶ್ರವಣ ತಪಾಸಣೆ ಏಕೆ ಮುಖ್ಯ': 'screening_why',
      'ಶ್ರವಣ ತಪಾಸಣೆ ಹೇಗೆ ಮಾಡುತ್ತಾರೆ': 'screening_how',
      'ರೆಫರ್ ಎಂದರೆ ಏನು': 'result_refer',
      'ಮಗುವಿಗೆ ಜ್ವರ ಇದೆ': 'fever',
      'ಮಗುವಿಗೆ ಕಾಮಾಲೆ ಇದೆ': 'jaundice',
      'ಮಗುವಿನ ಕಿವಿಯಿಂದ ಕೀವು ಬರುತ್ತಿದೆ': 'ear_infection',
      'ಮಗುವಿನ ಕಿವಿಗೆ ಎಣ್ಣೆ ಹಾಕಬಹುದೇ': 'ear_care',
      'ಲಸಿಕೆ ಯಾವಾಗ ಹಾಕಿಸಬೇಕು': 'vaccines',
      'ಮಗು ಶಬ್ದಕ್ಕೆ ಪ್ರತಿಕ್ರಿಯಿಸುತ್ತಿಲ್ಲ': 'warning_signs',
      'ಮಗುವಿಗೆ ಕೆಮ್ಮು ಮತ್ತು ನೆಗಡಿ ಇದೆ': 'cough_cold',
      'ಮಗುವಿಗೆ ಭೇದಿ ಆಗುತ್ತಿದೆ': 'diarrhoea',
      'ಶ್ರವಣ ಸಾಧನ ಬೇಕೇ': 'hearing_loss_help',
      'ಆ್ಯಪ್ ಹೇಗೆ ಬಳಸುವುದು': 'app_help',
      // Marathi
      'OAE चाचणी म्हणजे काय': 'oae',
      'श्रवण तपासणी का महत्त्वाची आहे': 'screening_why',
      'रेफर म्हणजे काय': 'result_refer',
      'बाळाला ताप आहे': 'fever',
      'बाळाला कावीळ झाली आहे': 'jaundice',
      'बाळाच्या कानातून पाणी येते': 'ear_infection',
      'बाळाच्या कानात तेल घालावे का': 'ear_care',
      'लसीकरण कधी करायचे': 'vaccines',
      'बाळ आवाजाला प्रतिसाद देत नाही': 'warning_signs',
      'बाळ कधी बोलायला लागते': 'milestones',
      'बाळ आवाजाकडे कधी वळते': 'milestones',
      'बाळ आवाजाकडे वळत नाही': 'warning_signs',
      'बाळाला खोकला आणि सर्दी आहे': 'cough_cold',
      'बाळाला जुलाब होत आहेत': 'diarrhoea',
      'श्रवणयंत्र कुठे मिळेल': 'hearing_loss_help',
      'अॅप कसे वापरायचे': 'app_help',
    };

    for (final MapEntry(key: q, value: id) in cases.entries) {
      test(q, () {
        final r = engine.reply(q, 'en');
        expect(r.topicId, id, reason: 'kind ${r.kind}');
        expect(r.answered, isTrue);
      });
    }
  });

  group('danger signs come first', () {
    const urgent = [
      'My baby is having a seizure and has fever',
      'Baby is not breathing',
      'What are the danger signs in a newborn?',
      'Baby is not feeding and very sleepy',
      'Call an ambulance',
      'बच्चा बेहोश है',
      'बच्चे को दौरे पड़ रहे हैं',
      'ಮಗುವಿಗೆ ಫಿಟ್ಸ್ ಬರುತ್ತಿದೆ',
      'बाळ बेशुद्ध आहे',
    ];
    for (final q in urgent) {
      test(q, () {
        final r = engine.reply(q, 'en');
        expect(r.kind, ChatReplyKind.urgent);
        expect(r.topicId, ChatEngine.urgentTopicId);
      });
    }

    test('the other topic in the question is offered next', () {
      expect(engine.reply('My baby is having a seizure and has fever', 'en').suggestions.first, 'fever');
    });

    test('"dangerous" in a hearing question does not trigger the urgent answer', () {
      expect(engine.reply('Is loud noise dangerous for my baby?', 'en').topicId, 'noise');
    });

    test('दौरा meaning "visit" is not a fit', () {
      expect(engine.reply('डॉक्टर का दौरा कब है', 'hi').kind, isNot(ChatReplyKind.urgent));
    });
  });

  group('declines anything outside baby health', () {
    const offTopic = [
      'Who is the prime minister of India?',
      'Tell me a joke',
      'Write a python program to sort a list',
      'What is the capital of France?',
      'How to pass the exam',
      'Best mobile phone under 10000',
      'Cricket score today',
      'How to cook rice',
      'Temperature in Delhi today',
      'Book a train ticket',
      'This shirt fits well',
      'प्रधानमंत्री कौन है',
      'आज मौसम कैसा है',
      'एक चुटकुला सुनाओ',
      'ಇಂದಿನ ಹವಾಮಾನ ಹೇಗಿದೆ',
      'ಒಂದು ಸಿನಿಮಾ ಹೆಸರು ಹೇಳಿ',
      'पंतप्रधान कोण आहेत',
      'आज हवामान कसे आहे',
      'एक विनोद सांगा',
      'मेरे पास पैसे नहीं हैं',
    ];
    for (final q in offTopic) {
      test(q, () {
        final r = engine.reply(q, 'en');
        expect(r.kind, ChatReplyKind.outOfScope, reason: 'got ${r.topicId}');
        expect(r.text, chatReplies['outOfScope']!['en']);
        expect(r.suggestions, isNotEmpty);
      });
    }

    test('the refusal is in the chosen language', () {
      for (final l in _langs) {
        expect(engine.reply('Tell me a joke', l).text, chatReplies['outOfScope']![l]);
      }
    });
  });

  group('baby questions without a ready answer go to a health worker', () {
    const questions = [
      'My baby has a rash',
      'How much should my baby weigh?',
      'बच्चे को उल्टी हो रही है',
      'ಮಗುವಿಗೆ ವಾಂತಿ ಆಗುತ್ತಿದೆ',
      'बाळाला उलटी होत आहे',
    ];
    for (final q in questions) {
      test(q, () {
        final r = engine.reply(q, 'en');
        expect(r.kind, ChatReplyKind.unknown, reason: 'got ${r.topicId}');
        expect(r.suggestions, isNotEmpty);
      });
    }
  });

  group('small talk', () {
    const greetings = ['hi', 'Hello!', 'good morning', 'how are you', 'help', 'please help me', 'नमस्ते', 'ನಮಸ್ಕಾರ', 'नमस्कार'];
    const thanks = ['thank you', 'Thanks a lot', 'धन्यवाद', 'ಧನ್ಯವಾದಗಳು', 'आभारी आहे'];
    for (final q in greetings) {
      test('greeting: $q', () => expect(engine.reply(q, 'en').kind, ChatReplyKind.greeting));
    }
    for (final q in thanks) {
      test('thanks: $q', () => expect(engine.reply(q, 'en').kind, ChatReplyKind.thanks));
    }
  });

  group('replies', () {
    test('answers come in the chosen language', () {
      for (final l in _langs) {
        final r = engine.reply('What is OAE?', l);
        expect(r.text, engine.topic('oae')!.answerIn(l));
      }
    });

    test('a follow-up about the same or a related topic is understood', () {
      expect(engine.reply('and yellow eyes?', 'en').answered, isFalse);
      expect(engine.reply('and yellow eyes?', 'en', previousTopic: 'jaundice').topicId, 'jaundice');
      // "clean" is an ear-care word; ear_care follows on from ear_infection, not from milestones.
      expect(engine.reply('how to clean my house', 'en', previousTopic: 'milestones').answered, isFalse);
      expect(engine.reply('how to clean them', 'en', previousTopic: 'ear_infection').topicId, 'ear_care');
      // A vague follow-up is sent to a health worker instead of being declined…
      expect(engine.reply('What should I do now?', 'en').kind, ChatReplyKind.outOfScope);
      expect(engine.reply('What should I do now?', 'en', previousTopic: 'result_refer').kind, ChatReplyKind.unknown);
      // …but something clearly about another subject is still declined.
      expect(engine.reply('Book a train ticket', 'en', previousTopic: 'result_refer').kind, ChatReplyKind.outOfScope);
    });

    test('suggestions are real topics, never the answered one, at most three', () {
      for (final t in chatTopics) {
        final r = engine.answerTopic(t.id, 'en');
        expect(r.topicId, t.id);
        expect(r.suggestions, isNot(contains(t.id)));
        expect(r.suggestions.length, inInclusiveRange(1, 3));
      }
    });

    test('tapping the danger-signs topic is marked urgent', () {
      expect(engine.answerTopic('danger_signs', 'hi').kind, ChatReplyKind.urgent);
    });
  });

  group('conversation', () {
    test('a question gets an answer in the chosen language, with topics to try next', () async {
      final chat = ChatbotProvider(replyDelay: Duration.zero)..setLanguage(AppLanguage.kannada);
      final reply = await chat.sendMessage('What is OAE?');
      expect(chat.messages.map((m) => m.role), [MessageRole.user, MessageRole.assistant]);
      expect(reply!.content, engine.topic('oae')!.answerIn('kn'));
      expect(reply.languageCode, 'kn');
      expect(reply.suggestions, isNotEmpty);
      expect(chat.isLoading, isFalse);
    });

    test('a tapped topic shows its title as the question', () async {
      final chat = ChatbotProvider(replyDelay: Duration.zero)..setLanguage(AppLanguage.hindi);
      await chat.askTopic('fever');
      expect(chat.messages.first.content, engine.topic('fever')!.titleIn('hi'));
      expect(chat.messages.last.topicId, 'fever');
    });

    test('a follow-up uses the topic of the last answer', () async {
      final chat = ChatbotProvider(replyDelay: Duration.zero);
      await chat.sendMessage('My baby has jaundice');
      final reply = await chat.sendMessage('and yellow eyes?');
      expect(reply!.topicId, 'jaundice');
    });

    test('empty text is ignored', () async {
      final chat = ChatbotProvider(replyDelay: Duration.zero);
      expect(await chat.sendMessage('   '), isNull);
      expect(chat.messages, isEmpty);
    });

    test('clearing the chat drops an answer that is still coming', () async {
      final chat = ChatbotProvider(replyDelay: const Duration(milliseconds: 20));
      final pending = chat.sendMessage('What is ABR?');
      expect(chat.isLoading, isTrue);
      expect(await chat.sendMessage('What is OAE?'), isNull, reason: 'one question at a time');
      chat.clearHistory();
      expect(await pending, isNull);
      expect(chat.messages, isEmpty);
      expect(chat.isLoading, isFalse);
    });
  });

  group('read aloud', () {
    test('no bullets, a pause per line, ranges read out', () {
      final s = ChatEngine.forSpeech('What most babies do:\n• 0–3 months: startle\n• 3-6 months: coo.', 'en');
      expect(s, 'What most babies do: 0 to 3 months: startle. 3 to 6 months: coo.');
      expect(ChatEngine.forSpeech('• 0–3 महीने: चौंकते हैं', 'hi'), '0 से 3 महीने: चौंकते हैं।');
    });

    test('every answer can be read aloud in every language', () {
      for (final t in chatTopics) {
        for (final l in _langs) {
          final s = ChatEngine.forSpeech(t.answerIn(l), l);
          expect(s, isNot(contains('•')));
          expect(s, isNot(contains('\n')));
        }
      }
    });
  });
}
