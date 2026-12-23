import 'models.dart';

int _now() => DateTime.now().millisecondsSinceEpoch;

Paper tourismPaper1() {
  const itinerary = '''PROPOSED ITINERARY: Nkosi family, Johannesburg to Cape Town

| Day | Plan |
|-----|------|
| Day 1 | 06:40 flight from OR Tambo, arrive Cape Town 08:55. Check in at hotel on the V&A Waterfront. |
| Day 2 | Table Mountain cableway in the morning; Robben Island tour in the afternoon. |
| Day 3 | Full-day Cape Peninsula tour (Cape of Good Hope, Boulders Beach). |
| Day 4 | Free day; shopping at the V&A Waterfront. |
| Day 5 | Winelands tour (Stellenbosch and Franschhoek). |
| Day 6 | Kirstenbosch Botanical Garden; sunset at Signal Hill. |
| Day 7 | 10:00 flight back to Johannesburg. |

Costs: flights R9 800 (both travellers); hotel R1 250 per night;
car hire R450 per day; meals R400 per person per day; activities R2 500 in total.
Budget: R30 000.''';

  const arrivals = '''FOREIGN ARRIVALS TO SOUTH AFRICA (thousands)

| Region | 2023 | 2024 |
| Africa land markets | 6 800 | 7 140 |
| Europe | 1 250 | 1 375 |
| North America | 420 | 455 |
| Asia | 260 | 273 |''';

  return Paper(
    id: 'sample-tourism-p1',
    subjectId: 'tourism',
    paperNumber: 1,
    title: 'Tourism Paper 1: Written Theory (Sample)',
    year: 2025,
    session: 'November',
    difficulty: 'Standard',
    durationMinutes: 180,
    totalMarks: 200,
    isSample: true,
    status: 'approved',
    createdAtMs: _now(),
    sections: [
      PaperSection(
        id: 'tour1-a',
        title: 'Section A: Short questions',
        instructions: 'Answer all the questions. Choose the correct answer for each multiple-choice question.',
        questions: [
          QuestionItem(
            id: 'tour1-1',
            number: '1.1',
            prompt: 'Which ONE of the following is a tourism sector?',
            marks: 2,
            type: QuestionType.mcq,
            options: ['Itinerary', 'Accommodation', 'Foreign exchange rate', 'Time zone'],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: Accommodation. It is one of the tourism sectors.',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Tourism sectors',
            ),
          ),
          QuestionItem(
            id: 'tour1-2',
            number: '1.2',
            prompt: 'South Africa is on SAST (UTC+2). A flight leaves Johannesburg at 18:00 and lands in '
                'London (UTC+0) 11 hours later. What is the local arrival time in London?',
            marks: 2,
            type: QuestionType.mcq,
            options: ['03:00', '05:00', '07:00', '09:00'],
            correctIndex: 0,
            memo: MemoItem(
              answer: 'A: 03:00. 18:00 + 11 h = 05:00 SAST; London is 2 hours behind, so 03:00.',
              rubric: ['A (2)'],
              cognitiveLevel: 'Application',
              topic: 'Map work',
            ),
          ),
          QuestionItem(
            id: 'tour1-3',
            number: '1.3',
            prompt: 'Which ONE of the following is a UNESCO World Heritage Site in South Africa?',
            marks: 2,
            type: QuestionType.mcq,
            options: ['Gold Reef City', 'Robben Island', 'uShaka Marine World', 'Sun City'],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: Robben Island.',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Culture and heritage',
            ),
          ),
          QuestionItem(
            id: 'tour1-4',
            number: '1.4',
            prompt: 'What does the Tourism Grading Council of South Africa award to establishments?',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'A trading licence',
              'A star grading',
              'An air operator certificate',
              'A visa',
            ],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: A star grading from one to five stars.',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Tourism sectors',
            ),
          ),
          QuestionItem(
            id: 'tour1-5',
            number: '1.5',
            prompt: 'Which document is required for a South African citizen to travel to Kenya?',
            marks: 2,
            type: QuestionType.mcq,
            options: ['A driver\'s licence', 'A passport', 'A birth certificate', 'A school report'],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: A valid passport.',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Tour planning',
            ),
          ),
          QuestionItem(
            id: 'tour1-6',
            number: '1.6',
            prompt: 'Which ONE of the following best describes responsible tourism?',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'Maximising profit for tour operators',
              'Travelling only to five-star resorts',
              'Minimising negative social, economic and environmental impacts',
              'Avoiding all contact with local communities',
            ],
            correctIndex: 2,
            memo: MemoItem(
              answer: 'C: Minimising negative impacts while supporting local benefits.',
              rubric: ['C (2)'],
              cognitiveLevel: 'Comprehension',
              topic: 'Sustainable tourism',
            ),
          ),
          QuestionItem(
            id: 'tour1-7',
            number: '1.7',
            prompt: 'What is domestic tourism?',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'Travel by foreign visitors into a country',
              'Travel by residents within their own country',
              'Travel between neighbouring countries',
              'Travel for business only',
            ],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: Travel by residents within their own country.',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Domestic tourism',
            ),
          ),
          QuestionItem(
            id: 'tour1-8',
            number: '1.8',
            prompt: 'A tourist from Namibia visiting South Africa is an example of a ...',
            marks: 2,
            type: QuestionType.mcq,
            options: ['domestic tourist', 'regional tourist', 'inbound tourist from Europe', 'transit passenger'],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: Regional tourist (from an African country).',
              rubric: ['B (2)'],
              cognitiveLevel: 'Comprehension',
              topic: 'Domestic tourism',
            ),
          ),
          QuestionItem(
            id: 'tour1-9',
            number: '1.9',
            prompt: 'In the marketing mix, "place" refers to ...',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'the location of the head office',
              'how and where the product is made available to customers',
              'the price of the product',
              'the advertising budget',
            ],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: How and where the product is made available (distribution channels).',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Marketing',
            ),
          ),
          QuestionItem(
            id: 'tour1-10',
            number: '1.10',
            prompt: 'Which THREE aspects form the triple bottom line of sustainable tourism?',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'Profit, price and promotion',
              'Economic, social and environmental',
              'Transport, accommodation and attractions',
              'Domestic, regional and international',
            ],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: Economic, social and environmental sustainability.',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Sustainable tourism',
            ),
          ),
          QuestionItem(
            id: 'tour1-11',
            number: '1.11',
            prompt: 'Name FIVE tourism sectors.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Accommodation, food and beverage, transport, attractions, tour operators/travel agents, '
                  'events and conferences, tourism information services.',
              rubric: ['One mark per correct sector, maximum 5'],
              cognitiveLevel: 'Knowledge',
              topic: 'Tourism sectors',
            ),
          ),
          QuestionItem(
            id: 'tour1-12',
            number: '1.12',
            prompt: 'Name the three A\'s of tourism and explain ONE of them.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Attractions, amenities/access, accommodation. Attractions are the places or activities '
                  'that draw tourists to a destination.',
              rubric: [
                'Attractions (1)',
                'Amenities / access (1)',
                'Accommodation (1)',
                'Explanation of one A (2)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Tourism sectors',
            ),
          ),
          QuestionItem(
            id: 'tour1-13',
            number: '1.13',
            prompt: 'Differentiate between inbound and outbound tourism.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Inbound tourism is when foreign visitors travel into a country. Outbound tourism is '
                  'when residents of a country travel to another country.',
              rubric: [
                'Inbound correct (2)',
                'Outbound correct (2)',
                'Clear contrast/example (1)',
              ],
              cognitiveLevel: 'Comprehension',
              topic: 'Domestic tourism',
            ),
          ),
          QuestionItem(
            id: 'tour1-14',
            number: '1.14',
            prompt: 'Give FIVE reasons why people travel.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Business, visiting friends and family, leisure/holiday, education, medical, religious, '
                  'sport, culture and heritage.',
              rubric: ['One mark per valid reason, maximum 5'],
              cognitiveLevel: 'Knowledge',
              topic: 'Domestic tourism',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'tour1-b',
        title: 'Section B: Map work and tour planning; foreign exchange',
        instructions: 'Study the itinerary and the information below.\n\n$itinerary\n\n'
            'Exchange rate: R1,00 = US\$0,055; US\$1,00 = R18,18.',
        questions: [
          QuestionItem(
            id: 'tour1-15',
            number: '2.1',
            prompt: 'Study the itinerary and identify TWO planning errors or problems. Explain each one.',
            marks: 5,
            type: QuestionType.dataResponse,
            memo: MemoItem(
              answer: 'The Robben Island tour is booked in the afternoon after Table Mountain; weather delays '
                  'make this risky and the two trips together are too long. There is no rest day after a '
                  'long travel day. The winelands tour began without a note about not drinking and driving. '
                  'Day 7 flight at 10:00 needs an early departure from the hotel that is not planned.',
              rubric: [
                'Two valid problems identified (2)',
                'Explanation of why each is a problem (2)',
                'Suggestion to fix one problem (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Tour planning',
            ),
          ),
          QuestionItem(
            id: 'tour1-16',
            number: '2.2',
            prompt: 'Calculate the flight time from Johannesburg (depart 06:40) to Cape Town (arrive 08:55). '
                'Both cities are on the same time zone.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '08:55 - 06:40 = 2 hours 15 minutes.',
              rubric: ['Correct subtraction (2)', '2 h 15 min (1)'],
              cognitiveLevel: 'Application',
              topic: 'Map work',
            ),
          ),
          QuestionItem(
            id: 'tour1-17',
            number: '2.3',
            prompt: 'A tourist departs Cape Town at 23:30 (SAST) and flies 11 hours 30 minutes to London '
                '(UTC+0). Calculate the local arrival time in London.',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '23:30 + 11:30 = 11:00 SAST next day. London is 2 hours behind, so 09:00 local time.',
              rubric: [
                'Adds flight time correctly (2)',
                'Adjusts for 2-hour time difference (1)',
                '09:00 (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Map work',
            ),
          ),
          QuestionItem(
            id: 'tour1-18',
            number: '2.4',
            prompt: 'The family needs US\$400 for spending money. Calculate the rand cost at R18,18 per dollar.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '400 x 18,18 = R7 272,00.',
              rubric: ['Multiply by the rate (2)', 'R7 272,00 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Foreign exchange',
            ),
          ),
          QuestionItem(
            id: 'tour1-19',
            number: '2.5',
            prompt: 'Mr Nkosi exchanges R9 000,00 for US dollars at R1 = US\$0,055. Calculate how many '
                'US dollars he receives. Round to the nearest dollar.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '9 000 x 0,055 = US\$495.',
              rubric: ['Multiply by 0,055 (2)', 'US\$495 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Foreign exchange',
            ),
          ),
          QuestionItem(
            id: 'tour1-20',
            number: '2.6',
            prompt: 'Calculate the total estimated cost of the trip and state whether the family stays '
                'within their R30 000 budget.',
            marks: 8,
            type: QuestionType.dataResponse,
            table: [
              ['Item', 'Calculation', 'Amount'],
              ['Flights (2 people)', 'given', 'R9 800'],
              ['Hotel (6 nights)', '6 x R1 250', ''],
              ['Car hire (7 days)', '7 x R450', ''],
              ['Meals (2 people, 7 days)', '2 x 7 x R400', ''],
              ['Activities', 'given', 'R2 500'],
              ['TOTAL', '', ''],
            ],
            memo: MemoItem(
              answer: 'Hotel R7 500; car hire R3 150; meals R5 600; activities R2 500. '
                  'Total = 9 800 + 7 500 + 3 150 + 5 600 + 2 500 = R28 550. '
                  'They are within budget with R1 450 to spare.',
              rubric: [
                'Hotel R7 500 (1)',
                'Car hire R3 150 (1)',
                'Meals R5 600 (2)',
                'Correct total R28 550 (3)',
                'Conclusion: within budget, R1 450 left (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Tour planning',
            ),
          ),
          QuestionItem(
            id: 'tour1-21',
            number: '2.7',
            prompt: 'Recommend TWO ways the family can reduce the cost of the trip, with an amount for each.',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Examples: use a shuttle instead of car hire (saves part of R3 150); self-catering '
                  'breakfasts (saves part of R5 600); travel outside peak season for cheaper flights; '
                  'choose a cheaper hotel.',
              rubric: [
                'Two practical suggestions (2)',
                'Amount or estimate of saving (2)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Tour planning',
            ),
          ),
          QuestionItem(
            id: 'tour1-22',
            number: '2.8',
            prompt: 'Plan a THREE-day itinerary for a German tourist visiting Gauteng. Include three '
                'attractions and give a reason for each.',
            marks: 6,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Example: Day 1 arrive and visit the Apartheid Museum (history and heritage); '
                  'Day 2 Soweto tour including Vilakazi Street and Hector Pieterson Museum (culture and '
                  'heritage); Day 3 Cradle of Humankind (UNESCO site) and Lesedi Cultural Village. '
                  'Evening in Sandton/Maboneng for food and craft markets.',
              rubric: [
                'Three days with activities (3)',
                'Three named attractions (1)',
                'Valid reasons for two attractions (2)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Tour planning',
            ),
          ),
          QuestionItem(
            id: 'tour1-23',
            number: '2.9',
            prompt: 'Name THREE travel documents the family needs and give ONE reason for travel insurance.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Passport, airline ticket/boarding pass, visa (where required), identity document, '
                  'travel insurance. Insurance covers medical costs, cancelled flights, lost luggage or theft.',
              rubric: [
                'Three documents (3)',
                'Reason for insurance: medical cover or cancellation/luggage cover (2)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Tour planning',
            ),
          ),
          QuestionItem(
            id: 'tour1-24',
            number: '2.10',
            prompt: 'Calculate the cost of the trip per person (use the total from 2.6).',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R28 550 / 2 = R14 275,00 per person.',
              rubric: ['Divide by 2 (2)', 'R14 275,00 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Tour planning',
            ),
          ),
          QuestionItem(
            id: 'tour1-25',
            number: '2.11',
            prompt: 'On a 1:250 000 map, the distance between two towns is 6,4 cm. Calculate the real '
                'distance in kilometres.',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '6,4 x 250 000 = 1 600 000 cm = 16 km.',
              rubric: ['Multiply by scale (1)', 'Convert cm to km (2)', '16 km (1)'],
              cognitiveLevel: 'Application',
              topic: 'Map work',
            ),
          ),
          QuestionItem(
            id: 'tour1-26',
            number: '2.12',
            prompt: 'Which type of map would be best for planning a hiking trail? Give ONE reason.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'A topographic map, because it shows contours, rivers and paths (detail).',
              rubric: ['Topographic map (1)', 'Valid reason (1)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Map work',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'tour1-c',
        title: 'Section C: Attractions, culture and heritage, marketing',
        instructions: 'Answer all the questions.',
        questions: [
          QuestionItem(
            id: 'tour1-27',
            number: '3.1',
            prompt: 'Match each attraction to its province:\n'
                '(a) Robben Island\n(b) Kruger National Park\n(c) uShaka Marine World\n'
                '(d) Vredefort Dome\n(e) Valley of Desolation',
            marks: 5,
            type: QuestionType.shortAnswer,
            options: [
              'Western Cape',
              'Mpumalanga / Limpopo',
              'KwaZulu-Natal',
              'Free State',
              'Eastern Cape',
            ],
            memo: MemoItem(
              answer: '(a) Western Cape; (b) Mpumalanga/Limpopo; (c) KwaZulu-Natal; (d) Free State; '
                  '(e) Eastern Cape.',
              rubric: ['One mark per correct match (5)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Attractions',
            ),
          ),
          QuestionItem(
            id: 'tour1-28',
            number: '3.2',
            prompt: 'Explain the difference between cultural tourism and heritage tourism. Give ONE example '
                'of each in South Africa.',
            marks: 4,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Cultural tourism focuses on the way of life of people (food, music, crafts, festivals), '
                  'e.g. Lesedi Cultural Village. Heritage tourism focuses on historical sites and objects '
                  'from the past, e.g. Robben Island or the Cradle of Humankind.',
              rubric: [
                'Cultural tourism explained (1)',
                'Heritage tourism explained (1)',
                'Example for cultural (1)',
                'Example for heritage (1)',
              ],
              cognitiveLevel: 'Comprehension',
              topic: 'Culture and heritage',
            ),
          ),
          QuestionItem(
            id: 'tour1-29',
            number: '3.3',
            prompt: 'A tour operator wants to launch a new township tour in Soweto. Describe how the '
                'operator can use the marketing mix (the 4 P\'s) for this tour.',
            marks: 8,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Product: a guided walking tour with a local host, lunch and craft visit. Price: '
                  'affordable weekend price for local families and a higher price for international '
                  'tourists. Place: sold through the operator\'s website, tour desks at hotels and travel '
                  'agents. Promotion: social media, partnerships with Soweto businesses, reviews and '
                  'flyers at tourism information offices.',
              rubric: [
                'Product described (2)',
                'Price described (2)',
                'Place described (2)',
                'Promotion described (2)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Marketing',
            ),
          ),
          QuestionItem(
            id: 'tour1-30',
            number: '3.4',
            prompt: 'Design a weekend package for a family with two young children. Give FOUR features and '
                'explain why each suits the family.',
            marks: 6,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Example: family room; child-friendly meals; short travel times; activities such as '
                  'a zoo or beach; safety and medical facilities nearby; flexible cancellation.',
              rubric: [
                'Four appropriate features (4)',
                'Explanation for two features (2)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Marketing',
            ),
          ),
          QuestionItem(
            id: 'tour1-31',
            number: '3.5',
            prompt: 'Name TWO world-famous attractions outside South Africa. For each, give the country and '
                'ONE reason why tourists visit it.',
            marks: 6,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Examples: Eiffel Tower (France) for its architecture and views; Great Wall of China '
                  '(China) for its history; Statue of Liberty (USA) for its symbolism; Pyramids of Giza '
                  '(Egypt) for ancient history; Taj Mahal (India) for its architecture and love story.',
              rubric: [
                'Two attractions named (2)',
                'Correct countries (2)',
                'Two reasons (2)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Attractions',
            ),
          ),
          QuestionItem(
            id: 'tour1-32',
            number: '3.6',
            prompt: 'Explain the AIDA model and apply it to an advertisement for a bushveld safari.',
            marks: 5,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Attention: striking photo of lions at sunset. Interest: mention of guided game drives '
                  'and luxury tents. Desire: "Walk where the wild things are". Action: book now with a '
                  'deposit before the season fills up.',
              rubric: [
                'AIDA explained (1)',
                'Attention example (1)',
                'Interest/desire examples (2)',
                'Action example (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Marketing',
            ),
          ),
          QuestionItem(
            id: 'tour1-33',
            number: '3.7',
            prompt: 'Explain why Robben Island is an important heritage site for South Africa and for '
                'international tourists.',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'It is a symbol of the struggle against apartheid, where Nelson Mandela was imprisoned. '
                  'It teaches reconciliation and is a UNESCO World Heritage Site that draws international '
                  'visitors interested in history and human rights.',
              rubric: [
                'Apartheid/prison history (1)',
                'Nelson Mandela link (1)',
                'UNESCO / international significance (1)',
                'Tourism value / education (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Culture and heritage',
            ),
          ),
          QuestionItem(
            id: 'tour1-34',
            number: '3.8',
            prompt: 'Study the table of foreign arrivals.\n(a) Calculate the percentage increase in European '
                'arrivals from 2023 to 2024 (3).\n(b) Calculate the total number of arrivals in 2024 (3).',
            marks: 6,
            type: QuestionType.dataResponse,
            table: [
              ['Region', '2023', '2024'],
              ['Africa land markets', '6 800', '7 140'],
              ['Europe', '1 250', '1 375'],
              ['North America', '420', '455'],
              ['Asia', '260', '273'],
            ],
            memo: MemoItem(
              answer: '(a) Increase 125; 125/1 250 x 100 = 10%.\n'
                  '(b) 7 140 + 1 375 + 455 + 273 = 9 243 thousand arrivals.',
              rubric: [
                '(a) Increase = 125 (1)',
                '(a) 125/1 250 x 100 (1)',
                '(a) 10% (1)',
                '(b) Correct addition (2)',
                '(b) 9 243 thousand (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Domestic tourism',
            ),
          ),
          QuestionItem(
            id: 'tour1-35',
            number: '3.9',
            prompt: 'Evaluate this slogan: "South Africa: everything you need, nothing you expected." '
                'Would it work for international tourists? Give ONE reason.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Any reasoned answer. It creates curiosity and suggests variety, but "nothing you '
                  'expected" could sound negative or unsafe.',
              rubric: [
                'Clear judgement (1)',
                'Reason linked to audience/tourism (2)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Marketing',
            ),
          ),
          QuestionItem(
            id: 'tour1-36',
            number: '3.10',
            prompt: 'Recommend THREE ways to market South Africa to domestic tourists.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Examples: affordable weekend packages on social media; loyalty programmes; '
                  'school holiday campaigns; promote hidden gems in each province; partnerships with '
                  'local radio stations.',
              rubric: ['One mark per valid recommendation (3)'],
              cognitiveLevel: 'Application',
              topic: 'Marketing',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'tour1-d',
        title: 'Section D: Tourism sectors; sustainable and responsible tourism',
        instructions: 'Answer all the questions.',
        questions: [
          QuestionItem(
            id: 'tour1-37',
            number: '4.1',
            prompt: 'Give the main function of each of these tourism sectors: transport, accommodation and '
                'tour operators.',
            marks: 6,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Transport moves tourists to and around destinations. Accommodation provides a place '
                  'to stay. Tour operators design, package and sell tours.',
              rubric: [
                'Transport function (2)',
                'Accommodation function (2)',
                'Tour operator function (2)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Tourism sectors',
            ),
          ),
          QuestionItem(
            id: 'tour1-38',
            number: '4.2',
            prompt: 'A lodge wants to apply the triple bottom line. Give ONE practical action for the '
                'economic, social and environmental pillar.',
            marks: 9,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Economic: employ local guides and buy from local suppliers. Social: train staff, '
                  'support a local school or clinic, respect local culture. Environmental: solar power, '
                  'water recycling, no single-use plastic, protect wildlife.',
              rubric: [
                'Economic action (3)',
                'Social action (3)',
                'Environmental action (3)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Sustainable tourism',
            ),
          ),
          QuestionItem(
            id: 'tour1-39',
            number: '4.3',
            prompt: 'List FOUR responsible-tourism practices that tourists should follow at a heritage site.',
            marks: 8,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Do not damage or remove heritage objects; follow the guide and marked paths; '
                  'respect local customs and dress codes; use local guides and buy local crafts; '
                  'do not litter; take photos only where allowed.',
              rubric: ['Two marks per valid practice, maximum 8'],
              cognitiveLevel: 'Knowledge',
              topic: 'Sustainable tourism',
            ),
          ),
          QuestionItem(
            id: 'tour1-40',
            number: '4.4',
            prompt: 'What is a code of conduct for tourists? Give ONE reason why it is important.',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'A set of rules and expected behaviour for visitors. It protects local people, culture '
                  'and the environment, and keeps the destination attractive.',
              rubric: ['Definition (2)', 'Reason (2)'],
              cognitiveLevel: 'Comprehension',
              topic: 'Sustainable tourism',
            ),
          ),
          QuestionItem(
            id: 'tour1-41',
            number: '4.5',
            prompt: 'Explain the difference between mass tourism and alternative tourism in terms of scale '
                'and impact.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Mass tourism involves large numbers of tourists, often with heavy environmental and '
                  'social impact; alternative tourism is smaller-scale and focuses on local benefit and low impact.',
              rubric: ['Mass tourism description (1)', 'Alternative tourism description (1)', 'Clear comparison (1)'],
              cognitiveLevel: 'Comprehension',
              topic: 'Sustainable tourism',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'tour1-e',
        title: 'Section E: Domestic, regional and international tourism; communication and customer care',
        instructions: 'Answer all the questions.\n\n$arrivals',
        questions: [
          QuestionItem(
            id: 'tour1-42',
            number: '5.1',
            prompt: 'Define domestic, regional and international tourism. Give ONE South African example of each.',
            marks: 6,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Domestic: residents travel inside their own country, e.g. a Gauteng family visiting Durban. '
                  'Regional: travel within the region/continent, e.g. a Namibian visiting Cape Town. '
                  'International: travel to or from another continent, e.g. a German tourist visiting South Africa.',
              rubric: [
                'Domestic definition (1) + example (1)',
                'Regional definition (1) + example (1)',
                'International definition (1) + example (1)',
              ],
              cognitiveLevel: 'Comprehension',
              topic: 'Domestic tourism',
            ),
          ),
          QuestionItem(
            id: 'tour1-43',
            number: '5.2',
            prompt: 'Using the table, calculate the percentage of all 2024 arrivals that came from Africa '
                'land markets. Round to one decimal place.',
            marks: 6,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Total 2024 = 9 243 thousand. 7 140 / 9 243 x 100 = 77,25... = 77,3%.',
              rubric: [
                'Total 9 243 (2)',
                'Correct fraction (2)',
                '77,3% (2)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Domestic tourism',
            ),
          ),
          QuestionItem(
            id: 'tour1-44',
            number: '5.3',
            prompt: 'Name FOUR barriers to effective communication with a tourist and give a solution for each.',
            marks: 8,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Language (use a translator or simple English); noise (move to a quiet area); '
                  'cultural misunderstanding (use respectful gestures, learn customs); physical barrier '
                  '(use a wheelchair ramp or written information); technical fault (have a backup).',
              rubric: [
                'Four barriers (4)',
                'Four matching solutions (4)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Communication and customer care',
            ),
          ),
          QuestionItem(
            id: 'tour1-45',
            number: '5.4',
            prompt: 'A guest complains that her room was not cleaned and her airport transfer was late. '
                'Write a short reply (4 marks) and give TWO actions the hotel should take (2 marks).',
            marks: 6,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Reply: apologise sincerely, acknowledge both problems, explain what will be done, '
                  'offer a concrete remedy (room cleaned immediately, refund/upgrade) and thank the guest. '
                  'Actions: investigate the housekeeping and transfer schedules; follow up with the guest and '
                  'train staff.',
              rubric: [
                'Apology and acknowledgement (2)',
                'Corrective action and follow-up in reply (2)',
                'Two practical actions (2)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Communication and customer care',
            ),
          ),
          QuestionItem(
            id: 'tour1-46',
            number: '5.5',
            prompt: 'Give TWO benefits of excellent customer service for a tourism business.',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Repeat business and positive word-of-mouth/reviews; fewer complaints; higher prices '
                  'justified; staff morale.',
              rubric: ['Two valid benefits (2)', 'Explanation of each (2)'],
              cognitiveLevel: 'Comprehension',
              topic: 'Communication and customer care',
            ),
          ),
        ],
      ),
    ],
  );
}

Paper consumerStudiesPaper1() {
  return Paper(
    id: 'sample-consumer-p1',
    subjectId: 'consumer',
    paperNumber: 1,
    title: 'Consumer Studies Paper 1: Written Theory (Sample)',
    year: 2025,
    session: 'November',
    difficulty: 'Standard',
    durationMinutes: 180,
    totalMarks: 200,
    isSample: true,
    status: 'approved',
    createdAtMs: _now(),
    sections: [
      PaperSection(
        id: 'cons1-a',
        title: 'Section A: Short questions (all topics)',
        instructions: 'Answer all the questions. Choose the correct answer for each multiple-choice question.',
        questions: [
          QuestionItem(
            id: 'cons1-1',
            number: '1.1',
            prompt: 'Which ONE of the following is a consumer right in the Consumer Protection Act?',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'The right to a free product',
              'The right to fair value, good quality and safety',
              'The right to avoid all contracts',
              'The right to demand a discount',
            ],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: The right to fair value, good quality and safety.',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Consumer rights',
            ),
          ),
          QuestionItem(
            id: 'cons1-2',
            number: '1.2',
            prompt: 'Which food group is the main source of vitamin C?',
            marks: 2,
            type: QuestionType.mcq,
            options: ['Starchy foods', 'Vegetables and fruit', 'Protein foods', 'Fats and oils'],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: Vegetables and fruit.',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Food and nutrition',
            ),
          ),
          QuestionItem(
            id: 'cons1-3',
            number: '1.3',
            prompt: 'Cotton is a ...',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'synthetic fibre that dries quickly',
              'natural cellulose fibre that absorbs moisture',
              'protein fibre from an animal',
              'regenerated fibre made from wood pulp',
            ],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: A natural cellulose fibre that absorbs moisture.',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Clothing and textiles',
            ),
          ),
          QuestionItem(
            id: 'cons1-4',
            number: '1.4',
            prompt: 'The consumer\'s responsibility includes ...',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'reading labels and keeping proof of purchase',
              'demanding a refund without a receipt',
              'ignoring safety instructions',
              'signing a contract without reading it',
            ],
            correctIndex: 0,
            memo: MemoItem(
              answer: 'A: Reading labels and keeping proof of purchase.',
              rubric: ['A (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Consumer responsibilities',
            ),
          ),
          QuestionItem(
            id: 'cons1-5',
            number: '1.5',
            prompt: 'AIDA stands for ...',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'Attention, Interest, Desire, Action',
              'Advertising, Image, Design, Appeal',
              'Attention, Image, Demand, Attitude',
              'Action, Interest, Decision, Advertising',
            ],
            correctIndex: 0,
            memo: MemoItem(
              answer: 'A: Attention, Interest, Desire, Action.',
              rubric: ['A (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Marketing',
            ),
          ),
          QuestionItem(
            id: 'cons1-6',
            number: '1.6',
            prompt: 'Which ONE is a fixed expense in a household budget?',
            marks: 2,
            type: QuestionType.mcq,
            options: ['Groceries', 'Electricity', 'Rent', 'Entertainment'],
            correctIndex: 2,
            memo: MemoItem(
              answer: 'C: Rent. It stays the same each month.',
              rubric: ['C (2)'],
              cognitiveLevel: 'Comprehension',
              topic: 'Costing and budgeting',
            ),
          ),
          QuestionItem(
            id: 'cons1-7',
            number: '1.7',
            prompt: 'The safest way to cool hot food before storing it is to ...',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'leave it on the stove overnight',
              'place it in the fridge while still very hot',
              'cool it quickly and refrigerate within two hours',
              'cover it and put it in a warm cupboard',
            ],
            correctIndex: 2,
            memo: MemoItem(
              answer: 'C: Cool it quickly and refrigerate within two hours.',
              rubric: ['C (2)'],
              cognitiveLevel: 'Application',
              topic: 'Food safety',
            ),
          ),
          QuestionItem(
            id: 'cons1-8',
            number: '1.8',
            prompt: 'Which principle of design makes a room feel balanced?',
            marks: 2,
            type: QuestionType.mcq,
            options: ['Rhythm', 'Balance', 'Contrast', 'Texture'],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: Balance.',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Housing and interior',
            ),
          ),
          QuestionItem(
            id: 'cons1-9',
            number: '1.9',
            prompt: 'A business\'s target market is ...',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'all people in the country',
              'the specific group of customers most likely to buy the product',
              'the shops that sell the product',
              'the competitors of the business',
            ],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: The specific group most likely to buy.',
              rubric: ['B (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Entrepreneurship',
            ),
          ),
          QuestionItem(
            id: 'cons1-10',
            number: '1.10',
            prompt: 'Which ONE is a symptom of dehydration?',
            marks: 2,
            type: QuestionType.mcq,
            options: ['Dark urine and thirst', 'Increased energy', 'Bright yellow urine', 'Weight gain'],
            correctIndex: 0,
            memo: MemoItem(
              answer: 'A: Dark urine and thirst.',
              rubric: ['A (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Food and nutrition',
            ),
          ),
          QuestionItem(
            id: 'cons1-11',
            number: '1.11',
            prompt: 'Name FIVE consumer rights protected by the Consumer Protection Act.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Right to choose; information; fair value, good quality and safety; redress; privacy; '
                  'be heard; education.',
              rubric: ['One mark per right, maximum 5'],
              cognitiveLevel: 'Knowledge',
              topic: 'Consumer rights',
            ),
          ),
          QuestionItem(
            id: 'cons1-12',
            number: '1.12',
            prompt: 'Give FIVE responsibilities of a consumer.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Read labels and contracts; keep receipts; complain when necessary; use products safely; '
                  'respect the environment; pay debts.',
              rubric: ['One mark per responsibility, maximum 5'],
              cognitiveLevel: 'Knowledge',
              topic: 'Consumer responsibilities',
            ),
          ),
          QuestionItem(
            id: 'cons1-13',
            number: '1.13',
            prompt: 'Name the five food groups and give ONE main nutrient from each.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Starchy foods (carbohydrates); vegetables and fruit (vitamins, fibre); protein '
                  '(protein, iron); dairy (calcium); fats and oils (fat, fat-soluble vitamins).',
              rubric: ['One mark per group with a correct nutrient, maximum 5'],
              cognitiveLevel: 'Knowledge',
              topic: 'Food and nutrition',
            ),
          ),
          QuestionItem(
            id: 'cons1-15',
            number: '1.15',
            prompt: 'Name FOUR items that must appear on a food label in South Africa.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Product name, list of ingredients, net weight, best-before/expiry date, nutritional '
                  'information, manufacturer and address, storage instructions, allergens.',
              rubric: ['One mark per correct item, maximum 5'],
              cognitiveLevel: 'Knowledge',
              topic: 'Food safety',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'cons1-b',
        title: 'Section B: The Consumer',
        instructions: 'Answer all the questions.',
        questions: [
          QuestionItem(
            id: 'cons1-16',
            number: '2.1',
            prompt: 'A learner buys a pair of shoes that tear after two weeks. Explain the steps she should '
                'take to resolve the complaint, in the correct order.',
            marks: 6,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Return to the shop with the receipt and product; state the problem and ask for a '
                  'repair, replacement or refund; speak to the manager; put the complaint in writing if not '
                  'resolved; contact the National Consumer Commission/consumer protector; keep records.',
              rubric: [
                'Receipt and product (1)',
                'Ask shop for remedy (1)',
                'Manager (1)',
                'Written complaint (1)',
                'Formal body (1)',
                'Order and records (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Consumer rights',
            ),
          ),
          QuestionItem(
            id: 'cons1-17',
            number: '2.2',
            prompt: 'Describe how a cellphone advertisement uses AIDA to persuade a Grade 12 learner.',
            marks: 6,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Attention: bright images and a bold headline. Interest: features such as battery life '
                  'and camera. Desire: lifestyle images of friends using the phone. Action: "Buy now and get '
                  'a free cover" with a clear price and store.',
              rubric: [
                'Attention (1)',
                'Interest (1)',
                'Desire (2)',
                'Action (2)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Marketing',
            ),
          ),
          QuestionItem(
            id: 'cons1-18',
            number: '2.3',
            prompt: 'List FOUR things a consumer must check before signing a contract.',
            marks: 8,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'The total cost including interest and fees; the cancellation and cooling-off terms; '
                  'the payment dates and amounts; the duties of both parties; the duration; the complaints '
                  'procedure.',
              rubric: [
                'Four valid checks (4)',
                'Explanation of why each matters (4)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Consumer rights',
            ),
          ),
          QuestionItem(
            id: 'cons1-19',
            number: '2.4',
            prompt: 'Explain bait-and-switch advertising and give ONE way consumers can protect themselves.',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'A shop advertises a cheap product to attract customers, then says it is sold out and '
                  'pushes a more expensive product. Consumers should ask for the advertised price in writing '
                  'and report the shop to the consumer commission.',
              rubric: ['Definition (2)', 'Protection (2)'],
              cognitiveLevel: 'Comprehension',
              topic: 'Marketing',
            ),
          ),
          QuestionItem(
            id: 'cons1-20',
            number: '2.5',
            prompt: 'A family has a monthly income of R14 000. Fixed expenses are R7 200 and variable '
                'expenses are R5 100. Calculate the surplus or deficit and recommend ONE way to improve it.',
            marks: 6,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Total expenses = R12 300. Surplus = R14 000 - R12 300 = R1 700. '
                  'Save part of the surplus or reduce a variable expense such as entertainment.',
              rubric: [
                'Total expenses (2)',
                'R1 700 surplus (2)',
                'Valid recommendation (2)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Costing and budgeting',
            ),
          ),
          QuestionItem(
            id: 'cons1-21',
            number: '2.6',
            prompt: 'Explain the difference between a need and a want. Give ONE example of each from a '
                'Grade 12 learner\'s budget.',
            marks: 5,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Needs are essential for survival and wellbeing (transport to school, food). Wants '
                  'improve comfort or status (streaming subscription, branded sneakers).',
              rubric: [
                'Need explained (1)',
                'Want explained (1)',
                'Need example (1)',
                'Want example (1)',
                'Difference clear (1)',
              ],
              cognitiveLevel: 'Comprehension',
              topic: 'Costing and budgeting',
            ),
          ),
          QuestionItem(
            id: 'cons1-22',
            number: '2.7',
            prompt: 'Discuss TWO advantages and TWO disadvantages of buying on credit.',
            marks: 5,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Advantages: use the item immediately; build a credit record. Disadvantages: pay '
                  'interest so the item costs more; risk of debt and repossession; reduces future buying power.',
              rubric: [
                'Two advantages (2)',
                'Two disadvantages (2)',
                'Balanced conclusion (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Consumer rights',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'cons1-c',
        title: 'Section C: Food and Nutrition',
        instructions: 'Answer all the questions.',
        questions: [
          QuestionItem(
            id: 'cons1-23',
            number: '3.1',
            prompt: 'Plan a balanced supper for a pregnant teenager. Include three food groups, one drink '
                'and ONE reason for each choice.',
            marks: 8,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Example: grilled chicken with rice and spinach; a glass of milk; fruit for dessert. '
                  'Protein for growth, iron and B vitamins; starch for energy; spinach for iron and folate; '
                  'milk for calcium; fruit for vitamin C.',
              rubric: [
                'Three food groups with items (3)',
                'Drink (1)',
                'Reasons for two choices (2)',
                'Balanced and suitable for pregnancy (2)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Meal planning',
            ),
          ),
          QuestionItem(
            id: 'cons1-24',
            number: '3.2',
            prompt: 'Give FOUR food-safety rules for preparing chicken and explain why each is important.',
            marks: 8,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Wash hands and surfaces (prevents cross-contamination); keep raw chicken separate '
                  'from cooked food (avoids bacteria); cook to at least 74 degrees C (kills salmonella); '
                  'refrigerate leftovers within two hours (stops bacterial growth); use separate boards.',
              rubric: [
                'Four rules (4)',
                'Four matching reasons (4)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Food safety',
            ),
          ),
          QuestionItem(
            id: 'cons1-25',
            number: '3.3',
            prompt: 'Name THREE nutrition-related diseases and give ONE cause of each.',
            marks: 6,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Anaemia (iron deficiency); osteoporosis (calcium/vitamin D deficiency); scurvy '
                  '(vitamin C deficiency); obesity (excess energy); type 2 diabetes (high sugar diet and '
                  'inactivity); hypertension (too much salt).',
              rubric: [
                'Three diseases (3)',
                'Three matching causes (3)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Food and nutrition',
            ),
          ),
          QuestionItem(
            id: 'cons1-26',
            number: '3.4',
            prompt: 'Compare steaming and deep-frying as cooking methods. Give ONE advantage and ONE '
                'disadvantage of each.',
            marks: 4,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Steaming keeps nutrients and needs no fat, but takes longer and needs equipment. '
                  'Deep-frying is quick and adds flavour, but adds a lot of fat and can form harmful '
                  'compounds if the oil is too hot.',
              rubric: [
                'Steaming advantage (1)',
                'Steaming disadvantage (1)',
                'Frying advantage (1)',
                'Frying disadvantage (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Food and nutrition',
            ),
          ),
          QuestionItem(
            id: 'cons1-27',
            number: '3.5',
            prompt: 'A learner has a mass of 68 kg and a height of 1,72 m. Calculate her BMI and say what '
                'the result means. Use BMI = mass / (height in m)^2.',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'BMI = 68 / (1,72)^2 = 68 / 2,9584 = 22,99, about 23. This is in the healthy range '
                  '(18,5 - 24,9).',
              rubric: [
                'Formula substitution (1)',
                '2,9584 or correct square (1)',
                'BMI about 23 (1)',
                'Interpretation: healthy (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Food and nutrition',
            ),
          ),
          QuestionItem(
            id: 'cons1-28',
            number: '3.6',
            prompt: 'A family of four has R600 for a week of suppers. Plan a low-cost menu for THREE '
                'evenings and explain how you kept the cost low.',
            marks: 6,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Example: Monday - samp and beans with cabbage; Tuesday - chicken stew with rice and '
                  'carrots; Wednesday - vegetable and lentil curry with pap. Use cheap protein (beans, '
                  'lentils, eggs), seasonal vegetables, bulk staples and leftovers.',
              rubric: [
                'Three suitable meals (3)',
                'Cost-saving methods (2)',
                'Nutritional balance (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Meal planning',
            ),
          ),
          QuestionItem(
            id: 'cons1-29',
            number: '3.7',
            prompt: 'Explain why breakfast is important for a Grade 12 learner before an exam.',
            marks: 4,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'It restores blood glucose after the night, which supports concentration and memory; '
                  'it prevents hunger and low energy during the exam; a balanced breakfast provides protein '
                  'and fibre for sustained energy.',
              rubric: [
                'Energy/glucose point (2)',
                'Concentration point (1)',
                'Practical example (1)',
              ],
              cognitiveLevel: 'Comprehension',
              topic: 'Food and nutrition',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'cons1-d',
        title: 'Section D: Clothing',
        instructions: 'Answer all the questions.',
        questions: [
          QuestionItem(
            id: 'cons1-30',
            number: '4.1',
            prompt: 'Compare cotton and polyester for absorbency, drying time and care.',
            marks: 6,
            type: QuestionType.dataResponse,
            table: [
              ['Property', 'Cotton', 'Polyester'],
              ['Absorbency', '', ''],
              ['Drying time', '', ''],
              ['Care', '', ''],
            ],
            memo: MemoItem(
              answer: 'Cotton absorbs well but dries slowly and creases, so it needs ironing. Polyester '
                  'absorbs little, dries quickly, resists creasing and is easy to wash but can feel hot and '
                  'trap odour.',
              rubric: [
                'Absorbency comparison (2)',
                'Drying comparison (2)',
                'Care comparison (2)',
              ],
              cognitiveLevel: 'Comprehension',
              topic: 'Clothing and textiles',
            ),
          ),
          QuestionItem(
            id: 'cons1-31',
            number: '4.2',
            prompt: 'Explain what each care instruction means:\n(a) Hand wash, cold\n(b) Do not bleach\n'
                '(c) Warm iron\n(d) Dry in shade',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '(a) Wash by hand in cold water, not in a machine. (b) Bleach damages the fibre or '
                  'colour. (c) Iron at a medium temperature. (d) Keep out of direct sun to prevent fading.',
              rubric: ['One mark per correct explanation (4)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Clothing and textiles',
            ),
          ),
          QuestionItem(
            id: 'cons1-32',
            number: '4.3',
            prompt: 'A learner has a job interview at a bank. Recommend a suitable outfit and give THREE '
                'reasons for your choice.',
            marks: 6,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Example: a neatly ironed collared shirt, dark trousers or a knee-length skirt, closed '
                  'formal shoes and minimal jewellery. Reasons: professional image, suits the bank culture, '
                  'comfortable and modest, neat and clean shows respect for the interview.',
              rubric: [
                'Suitable outfit described (2)',
                'Three reasons (3)',
                'Fit and grooming mentioned (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Clothing and textiles',
            ),
          ),
          QuestionItem(
            id: 'cons1-33',
            number: '4.4',
            prompt: 'Explain TWO signs that a garment does not fit well, and ONE simple alteration that can fix each.',
            marks: 4,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Example: shoulder seams pull (choose a bigger size or let out the seam); trousers too '
                  'long (hem them); gaping button at the bust (move the button or add a hook).',
              rubric: [
                'Two signs (2)',
                'Two matching alterations (2)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Clothing and textiles',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'cons1-e',
        title: 'Section E: Housing and Interior',
        instructions: 'Answer all the questions.',
        questions: [
          QuestionItem(
            id: 'cons1-34',
            number: '5.1',
            prompt: 'Name FOUR factors that influence a family\'s choice of housing.',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Budget/affordability; size and age of family; location and transport; safety; '
                  'tenure (rent or buy); accessibility; climate.',
              rubric: ['One mark per factor, maximum 4'],
              cognitiveLevel: 'Knowledge',
              topic: 'Housing and interior',
            ),
          ),
          QuestionItem(
            id: 'cons1-35',
            number: '5.2',
            prompt: 'A small lounge has dark walls, one bright lamp and heavy curtains. Identify THREE '
                'elements or principles of design in the room and suggest one improvement.',
            marks: 6,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Colour (dark walls make the room feel small); light (single bright lamp creates harsh '
                  'contrast); texture (heavy curtains add weight). Improvement: paint the walls a light '
                  'neutral, add a second soft light and use lighter curtains to make the room feel bigger.',
              rubric: [
                'Three elements/principles identified (3)',
                'Explanation of effect (2)',
                'Improvement (1)',
              ],
              cognitiveLevel: 'Analysis',
              topic: 'Housing and interior',
            ),
          ),
          QuestionItem(
            id: 'cons1-36',
            number: '5.3',
            prompt: 'Give FIVE features of a sustainable house.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Solar panels or solar geyser; insulation; rainwater harvesting; water-saving fittings; '
                  'energy-efficient lighting; natural ventilation; recycled or local building materials.',
              rubric: ['One mark per feature, maximum 5'],
              cognitiveLevel: 'Knowledge',
              topic: 'Housing and interior',
            ),
          ),
          QuestionItem(
            id: 'cons1-37',
            number: '5.4',
            prompt: 'A floor plan shows a kitchen far from the dining area and no window in the main bedroom. '
                'Give TWO problems with this plan and ONE solution for each.',
            marks: 5,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Carrying food a long distance is impractical and dangerous (solution: move the dining '
                  'area nearer or add a serving hatch); a bedroom without a window has poor light and '
                  'ventilation (solution: add a window or skylight and mechanical ventilation).',
              rubric: [
                'Two problems (2)',
                'Two solutions (2)',
                'Clear reasoning (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Housing and interior',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'cons1-f',
        title: 'Section F: Entrepreneurship',
        instructions: 'Answer all the questions.',
        questions: [
          QuestionItem(
            id: 'cons1-38',
            number: '6.1',
            prompt: 'Name EIGHT components of a business plan.',
            marks: 8,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Business description; product/service; target market; market research and competitor '
                  'analysis; marketing plan; operations plan; management and staff; financial plan; risk '
                  'plan; goals/timeline.',
              rubric: ['One mark per component, maximum 8'],
              cognitiveLevel: 'Knowledge',
              topic: 'Entrepreneurship',
            ),
          ),
          QuestionItem(
            id: 'cons1-39',
            number: '6.2',
            prompt: 'A learner wants to sell cupcakes at school. Describe her target market and give ONE '
                'marketing action for each of the 4 P\'s.',
            marks: 8,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Target market: Grade 10-12 learners and teachers who want an affordable treat at '
                  'break. Product: cupcakes in three flavours, including a gluten-free option. Price: R10 '
                  'each or R50 for six. Place: sell at the tuckshop and take pre-orders on WhatsApp. '
                  'Promotion: posters, Instagram photos and a launch special.',
              rubric: [
                'Target market described (2)',
                'Product (1)',
                'Price (1)',
                'Place (2)',
                'Promotion (2)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Marketing',
            ),
          ),
          QuestionItem(
            id: 'cons1-40',
            number: '6.3',
            prompt: 'A learner makes 20 cupcakes. Ingredients cost R85, packaging R15 and labour is 2 hours '
                'at R40 per hour. She sells all 20 cupcakes at R12 each.\n'
                '(a) Calculate the total cost (3).\n(b) Calculate the income (2).\n(c) Calculate the profit (2).\n'
                '(d) Calculate the profit as a percentage of the cost price (3).',
            marks: 10,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: '(a) 85 + 15 + 80 = R180. (b) 20 x 12 = R240. (c) 240 - 180 = R60. '
                  '(d) 60/180 x 100 = 33,33%.',
              rubric: [
                '(a) Labour R80 (1), total R180 (2)',
                '(b) R240 (2)',
                '(c) R60 (2)',
                '(d) 60/180 x 100 (2), 33,33% (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Costing and budgeting',
            ),
          ),
          QuestionItem(
            id: 'cons1-41',
            number: '6.4',
            prompt: 'Name THREE legal requirements for a small food business and explain ONE of them.',
            marks: 6,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Register the business; obtain a certificate of acceptability from the municipality; '
                  'comply with food safety regulations; register for tax; have a trading licence. '
                  'The certificate of acceptability proves the premises and food handling meet health standards.',
              rubric: [
                'Three requirements (3)',
                'Explanation of one (2)',
                'Link to consumer safety (1)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Entrepreneurship',
            ),
          ),
          QuestionItem(
            id: 'cons1-42',
            number: '6.5',
            prompt: 'Discuss TWO ethical responsibilities of a young entrepreneur towards customers.',
            marks: 4,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Honest advertising and labelling (do not exaggerate or hide ingredients); safe and '
                  'good-quality products; fair prices; respect customer privacy; honour refunds and guarantees.',
              rubric: [
                'Two responsibilities (2)',
                'Explanation of each, including the link to trust (2)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Entrepreneurship',
            ),
          ),
          QuestionItem(
            id: 'cons1-43',
            number: '6.6',
            prompt: 'Do a SWOT analysis for the cupcake business: give ONE strength, ONE weakness, '
                'ONE opportunity and ONE threat.',
            marks: 4,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Strength: low start-up cost and a captive school market. Weakness: limited time '
                  'because of Matric. Opportunity: school events and sports days. Threat: competition '
                  'from the tuckshop and other learners, or load-shedding.',
              rubric: [
                'Strength (1)',
                'Weakness (1)',
                'Opportunity (1)',
                'Threat (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Entrepreneurship',
            ),
          ),
        ],
      ),
    ],
  );
}
