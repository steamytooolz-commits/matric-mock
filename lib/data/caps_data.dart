import 'models.dart';

/// Official CAPS Grade 12 November exam structures used by Matric Mock.
///
/// Values come from the DBE 2021 Grade 12 Examination Guidelines and the
/// November papers. Tourism and Consumer Studies each have ONE written theory
/// paper (200 marks, 3 hours). Their practical component is the PAT, which the
/// app shows as "Paper 2" and labels as a practical task.
class PaperSectionSpec {
  const PaperSectionSpec({
    required this.title,
    required this.marks,
    required this.guidance,
    this.types = const ['short', 'structured'],
  });

  final String title;
  final int marks;
  final String guidance;
  final List<String> types;
}

class PaperSpec {
  const PaperSpec({
    required this.number,
    required this.title,
    required this.durationMinutes,
    required this.totalMarks,
    required this.sections,
    this.notes = '',
    this.isPractical = false,
  });

  final int number;
  final String title;
  final int durationMinutes;
  final int totalMarks;
  final List<PaperSectionSpec> sections;
  final String notes;
  final bool isPractical;

  String get label => number == 1 ? 'Paper 1' : 'Paper 2';

  bool get isTimed => durationMinutes > 0;
}

class SubjectSpec {
  const SubjectSpec({
    required this.id,
    required this.name,
    required this.shortName,
    required this.accentValue,
    required this.blurb,
    required this.papers,
    required this.topics,
    required this.flashcards,
    required this.formulaSheet,
  });

  final String id;
  final String name;
  final String shortName;
  final int accentValue;
  final String blurb;
  final List<PaperSpec> papers;
  final List<String> topics;
  final List<Flashcard> flashcards;
  final List<String> formulaSheet;

  PaperSpec? paper(int number) {
    for (final p in papers) {
      if (p.number == number) return p;
    }
    return null;
  }
}

class Flashcard {
  const Flashcard(this.front, this.back);

  final String front;
  final String back;
}

class CapsData {
  CapsData._();

  static const english = SubjectSpec(
    id: 'english',
    name: 'English Home Language',
    shortName: 'English HL',
    accentValue: 0xFF6C8CFF,
    blurb: 'Language in context, literature and writing.',
    papers: [
      PaperSpec(
        number: 1,
        title: 'Language in Context',
        durationMinutes: 120,
        totalMarks: 70,
        notes: 'Section A: Comprehension (30). Section B: Summary (10). '
            'Section C: Language structures and conventions (30).',
        sections: [
          PaperSectionSpec(
            title: 'Section A: Comprehension',
            marks: 30,
            guidance: 'Comprehension on a prose passage, with vocabulary and '
                'inference questions. Include visual literacy where relevant.',
            types: ['short', 'structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Section B: Summary',
            marks: 10,
            guidance: 'Summarise a text in seven points, in your own words, in '
                'a single paragraph of 90-110 words.',
            types: ['structured'],
          ),
          PaperSectionSpec(
            title: 'Section C: Language structures and conventions',
            marks: 30,
            guidance: 'Language in context: parts of speech, sentence types, '
                'direct and indirect speech, active and passive voice, '
                'punctuation, concord, register and style.',
            types: ['short', 'structured', 'mcq'],
          ),
        ],
      ),
      PaperSpec(
        number: 2,
        title: 'Literature',
        durationMinutes: 150,
        totalMarks: 80,
        notes: 'Section A: Poetry (30). Section B: Novel (25). '
            'Section C: Drama (25). Answer two prescribed poems, the unseen '
            'poem, and one essay or contextual question from the novel AND one '
            'from the drama.',
        sections: [
          PaperSectionSpec(
            title: 'Section A: Poetry',
            marks: 30,
            guidance: 'Two prescribed poems (10 marks each) and one compulsory '
                'unseen poem (10 marks), contextual questions.',
            types: ['structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Section B: Novel',
            marks: 25,
            guidance: 'One question: essay (25) or contextual (25).',
            types: ['essay', 'structured'],
          ),
          PaperSectionSpec(
            title: 'Section C: Drama',
            marks: 25,
            guidance: 'One question: essay (25) or contextual (25).',
            types: ['essay', 'structured'],
          ),
        ],
      ),
      PaperSpec(
        number: 3,
        title: 'Writing',
        durationMinutes: 180,
        totalMarks: 100,
        notes: 'Section A: Essay (50). Section B: Two transactional texts '
            '(2 x 25 = 50).',
        sections: [
          PaperSectionSpec(
            title: 'Section A: Essay',
            marks: 50,
            guidance: 'Write one essay of 400-450 words on one of the topics: '
                'narrative, descriptive, argumentative, reflective or discursive.',
            types: ['essay'],
          ),
          PaperSectionSpec(
            title: 'Section B: Transactional texts',
            marks: 50,
            guidance: 'Write TWO transactional texts of 180-200 words each '
                '(25 marks each): e.g. e-mail, letter, review, interview, '
                'speech, blog, article.',
            types: ['essay'],
          ),
        ],
      ),
    ],
    topics: [
      'Comprehension',
      'Summary',
      'Visual literacy',
      'Language structures',
      'Poetry',
      'Novel',
      'Drama',
      'Essay writing',
      'Transactional writing',
    ],
    flashcards: [
      Flashcard('What does "tone" mean in a comprehension answer?',
          'The writer\'s attitude towards the subject, shown through word choice.'),
      Flashcard('How many points and words for the summary?',
          'Seven points, in one paragraph of about 90-110 words, in your own words.'),
      Flashcard('Active voice example',
          '"The learner answered the question." The subject does the action.'),
      Flashcard('Passive voice example',
          'The question was answered by the learner. Object becomes subject.'),
      Flashcard('What is a discursive essay?',
          'A balanced discussion of both sides of a topic, ending with a clear view.'),
      Flashcard('What is register?',
          'The level of formality of language suited to audience and purpose.'),
      Flashcard('Unseen poem approach',
          'Read twice; identify speaker, situation, tone, imagery and theme; '
              'quote to support every claim.'),
    ],
    formulaSheet: [
      'Essay: plan (5 min) - draft (35 min) - edit (10 min).',
      'Transactional text: format (5 marks), content (15), language (5).',
      'Summary: 7 points = about 1 mark per point plus 3 for language.',
    ],
  );

  static const mathsLit = SubjectSpec(
    id: 'maths_lit',
    name: 'Mathematical Literacy',
    shortName: 'Maths Lit',
    accentValue: 0xFF2FD1A6,
    blurb: 'Finance, data, maps, plans and measurement in real life.',
    papers: [
      PaperSpec(
        number: 1,
        title: 'Finance, Data Handling and Probability',
        durationMinutes: 180,
        totalMarks: 150,
        notes: '4-5 questions. Question 1: short Level 1 contexts, about 30 '
            'marks. Finance 60% (+/-5), Data Handling 35% (+/-5), '
            'Probability 5%.',
        sections: [
          PaperSectionSpec(
            title: 'Question 1: Short contexts (Level 1)',
            marks: 30,
            guidance: 'Mixed short questions on everyday finance, data and '
                'measurement, all Level 1.',
            types: ['short', 'mcq'],
          ),
          PaperSectionSpec(
            title: 'Question 2: Finance contexts',
            marks: 40,
            guidance: 'Contextual questions on financial documents, income and '
                'expenditure, budgets, loans and investments.',
            types: ['structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Question 3: Data handling and probability',
            marks: 40,
            guidance: 'Contextual questions on collecting, organising, '
                'summarising and interpreting data, with probability.',
            types: ['structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Question 4: Integrated finance and probability',
            marks: 40,
            guidance: 'Integrated contexts on finance and probability, including '
                'hire purchase, investments and chance.',
            types: ['structured', 'data'],
          ),
        ],
      ),
      PaperSpec(
        number: 2,
        title: 'Maps, Plans, Measurement and Finance',
        durationMinutes: 180,
        totalMarks: 150,
        notes: '4-5 questions. Question 1: short Level 1 contexts, about 30 '
            'marks. Maps and plans 40% (+/-5), Measurement 55% (+/-5), '
            'Probability 5%.',
        sections: [
          PaperSectionSpec(
            title: 'Question 1: Short contexts (Level 1)',
            marks: 30,
            guidance: 'Mixed short questions on maps, plans, measurement and '
                'related finance, all Level 1.',
            types: ['short', 'mcq'],
          ),
          PaperSectionSpec(
            title: 'Question 2: Maps and plans',
            marks: 40,
            guidance: 'Scale drawings, floor plans, elevation plans, route maps '
                'and related calculations.',
            types: ['structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Question 3: Measurement',
            marks: 40,
            guidance: 'Measurement of length, area, volume, temperature, time and '
                'speed in context.',
            types: ['structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Question 4: Integrated measurement and finance',
            marks: 40,
            guidance: 'Integrated contexts combining measurement and financial '
                'calculations.',
            types: ['structured', 'data'],
          ),
        ],
      ),
    ],
    topics: [
      'Financial documents',
      'Income and expenditure',
      'Budgets',
      'Loans and investments',
      'Data handling',
      'Probability',
      'Maps and plans',
      'Measurement',
      'Time and temperature',
    ],
    flashcards: [
      Flashcard('VAT rate in South Africa', '15%. Price with VAT = price x 1,15.'),
      Flashcard('Simple interest formula', 'SI = P x r x t, where t is in years.'),
      Flashcard('Compound interest formula', 'A = P(1 + r/n)^(n x t).'),
      Flashcard('Probability formula', 'P(event) = favourable outcomes / total outcomes.'),
      Flashcard('Mean, median, mode',
          'Mean = total / count. Median = middle value of ordered data. Mode = most frequent.'),
      Flashcard('Exchange rate method',
          'Foreign amount = rand amount / rate. Rand amount = foreign x rate.'),
      Flashcard('Map scale 1:50 000 means',
          '1 cm on the map = 50 000 cm = 0,5 km in real life.'),
      Flashcard('Volume of a rectangular box', 'V = length x breadth x height.'),
    ],
    formulaSheet: [
      'Perimeter: rectangle = 2(l + b); circle = 2 x pi x r.',
      'Area: rectangle = l x b; triangle = 1/2 x b x h; circle = pi x r^2.',
      'Volume: rectangular prism = l x b x h; cylinder = pi x r^2 x h.',
      'SI = P x r x t.  A = P(1 + i)^n.  Inflation: new = old x (1 + i)^n.',
      '1 km = 1 000 m; 1 m = 100 cm; 1 litre = 1 000 ml; 1 m^3 = 1 000 litres.',
      'Temperature: degrees F = (degrees C x 9/5) + 32.',
      'Speed = distance / time.  Cost = rate x quantity.',
    ],
  );

  static const tourism = SubjectSpec(
    id: 'tourism',
    name: 'Tourism',
    shortName: 'Tourism',
    accentValue: 0xFFFF9F43,
    blurb: 'South African and global tourism, map work and tour planning.',
    papers: [
      PaperSpec(
        number: 1,
        title: 'Written theory paper',
        durationMinutes: 180,
        totalMarks: 200,
        notes: 'One written paper, five compulsory sections: A short questions '
            '(40), B map work and tour planning plus foreign exchange (50), '
            'C attractions, culture and heritage, marketing (50), '
            'D tourism sectors, sustainable and responsible tourism (30), '
            'E domestic, regional and international tourism, communication and '
            'customer care (30).',
        sections: [
          PaperSectionSpec(
            title: 'Section A: Short questions',
            marks: 40,
            guidance: 'Multiple choice and short-response questions across all '
                'topics.',
            types: ['mcq', 'short'],
          ),
          PaperSectionSpec(
            title: 'Section B: Map work and tour planning; foreign exchange',
            marks: 50,
            guidance: 'Itineraries, travel documents, time zones, foreign '
                'exchange calculations and tourism map work.',
            types: ['structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Section C: Attractions, culture and heritage, marketing',
            marks: 50,
            guidance: 'South African and world attractions, heritage sites, '
                'marketing mix and customer profiles.',
            types: ['structured'],
          ),
          PaperSectionSpec(
            title: 'Section D: Tourism sectors; sustainable and responsible tourism',
            marks: 30,
            guidance: 'Sectors and their functions, triple bottom line, '
                'responsible tourism, codes of conduct.',
            types: ['structured'],
          ),
          PaperSectionSpec(
            title: 'Section E: Domestic, regional and international tourism',
            marks: 30,
            guidance: 'Types of tourists, statistics, communication and '
                'customer care.',
            types: ['structured', 'mcq'],
          ),
        ],
      ),
      PaperSpec(
        number: 2,
        title: 'Practical Assessment Task (PAT)',
        durationMinutes: 120,
        totalMarks: 100,
        isPractical: true,
        notes: 'Practice session for the Tourism PAT. The official PAT is a '
            'supervised task series (research, tour planning and presentation) '
            'worth 100 marks.',
        sections: [
          PaperSectionSpec(
            title: 'Task 1: Research and analysis',
            marks: 30,
            guidance: 'Research a South African destination and its tourism '
                'profile, then analyse the findings.',
            types: ['structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Task 2: Tour planning',
            marks: 40,
            guidance: 'Plan an itinerary with transport, accommodation, '
                'attractions, budget and timing.',
            types: ['structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Task 3: Presentation and evaluation',
            marks: 30,
            guidance: 'Present the tour and evaluate its sustainability and '
                'customer care.',
            types: ['structured', 'essay'],
          ),
        ],
      ),
    ],
    topics: [
      'Tourism sectors',
      'Map work',
      'Tour planning',
      'Foreign exchange',
      'Attractions',
      'Culture and heritage',
      'Marketing',
      'Tourism geography',
      'Global events',
      'Transport',
      'Communication and customer care',
      'Sustainable tourism',
    ],
    flashcards: [
      Flashcard('What are the three pillars of sustainable tourism?',
          'Economic, social and environmental sustainability (triple bottom line).'),
      Flashcard('Name the 3 A\'s of tourism',
          'Attractions, amenities and access (some add accommodation and activities).'),
      Flashcard('What is a time-zone difference from SAST?',
          'South Africa is UTC+2. London is UTC+0/1, so it is behind SA.'),
      Flashcard('What is a domestic tourist?',
          'A traveller who visits places inside their own country.'),
      Flashcard('What does the Tourism Grading Council do?',
          'Awards stars to accommodation and tourism establishments in South Africa.'),
      Flashcard('Foreign exchange: rand to dollar',
          'Divide the rand amount by the rand-dollar exchange rate.'),
      Flashcard('What is a UNESCO World Heritage Site?',
          'A place listed by UNESCO for outstanding cultural or natural value.'),
      Flashcard('What is the role of a tour operator?',
          'Designs, packages and sells tours, often through travel agents.'),
    ],
    formulaSheet: [
      'Foreign currency needed = rand amount / exchange rate.',
      'Time at destination = SA time + difference in hours.',
      'Tour cost per person = total cost / number of travellers.',
      'Budget = transport + accommodation + meals + activities + contingency.',
    ],
  );

  static const consumer = SubjectSpec(
    id: 'consumer',
    name: 'Consumer Studies',
    shortName: 'Consumer Studies',
    accentValue: 0xFFB983FF,
    blurb: 'Food, clothing, housing, consumer rights and entrepreneurship.',
    papers: [
      PaperSpec(
        number: 1,
        title: 'Written theory paper',
        durationMinutes: 180,
        totalMarks: 200,
        notes: 'All six questions are compulsory: A short questions across all '
            'topics (40), B The Consumer (40), C Food and Nutrition (40), '
            'D Clothing (20), E Housing and Interior (20), '
            'F Entrepreneurship (40).',
        sections: [
          PaperSectionSpec(
            title: 'Section A: Short questions (all topics)',
            marks: 40,
            guidance: 'Multiple choice and short-answer questions across the '
                'whole curriculum.',
            types: ['mcq', 'short'],
          ),
          PaperSectionSpec(
            title: 'Section B: The Consumer',
            marks: 40,
            guidance: 'Consumer rights and responsibilities, AIDA, buying '
                'decisions, contracts, complaints and consumer protection.',
            types: ['structured'],
          ),
          PaperSectionSpec(
            title: 'Section C: Food and Nutrition',
            marks: 40,
            guidance: 'Nutritional needs, food groups, meal planning, food '
                'safety, preparation methods and food-related illnesses.',
            types: ['structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Section D: Clothing',
            marks: 20,
            guidance: 'Textiles, garment choice, care, fit and wardrobe planning.',
            types: ['structured'],
          ),
          PaperSectionSpec(
            title: 'Section E: Housing and Interior',
            marks: 20,
            guidance: 'Housing needs, interior design elements and principles, '
                'sustainable living.',
            types: ['structured'],
          ),
          PaperSectionSpec(
            title: 'Section F: Entrepreneurship',
            marks: 40,
            guidance: 'Business plans, target market, marketing, costing, '
                'legal requirements and ethics.',
            types: ['structured', 'essay'],
          ),
        ],
      ),
      PaperSpec(
        number: 2,
        title: 'Practical task (PAT) - design and production',
        durationMinutes: 180,
        totalMarks: 100,
        isPractical: true,
        notes: 'Practical examination of 100 marks (25% of the end-of-year '
            'mark). Food Production: one 3-hour practical. Clothing or soft '
            'furnishings: 1-hour layout and cutting (6 marks) plus a 3-hour '
            'practical (94 marks).',
        sections: [
          PaperSectionSpec(
            title: 'Task 1: Planning and justification',
            marks: 30,
            guidance: 'Analyse the scenario, plan the product, justify choices '
                'for nutrition, fabric or interior needs.',
            types: ['structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Task 2: Production',
            marks: 50,
            guidance: 'Show the production process, technique, hygiene and '
                'safety, and product quality.',
            types: ['structured', 'data'],
          ),
          PaperSectionSpec(
            title: 'Task 3: Evaluation and marketing',
            marks: 20,
            guidance: 'Evaluate the product against the brief and describe how '
                'it could be sold.',
            types: ['structured', 'essay'],
          ),
        ],
      ),
    ],
    topics: [
      'Food and nutrition',
      'Meal planning',
      'Food safety',
      'Clothing and textiles',
      'Housing and interior',
      'Consumer rights',
      'Consumer responsibilities',
      'Entrepreneurship',
      'Marketing',
      'Costing and budgeting',
    ],
    flashcards: [
      Flashcard('Name the five food groups',
          'Starchy foods, vegetables and fruit, protein, dairy, fats and oils.'),
      Flashcard('What are the consumer rights in the Consumer Protection Act?',
          'Right to choose, information, fair value, safety, redress, privacy, '
              'and to be heard.'),
      Flashcard('What does AIDA stand for?',
          'Attention, Interest, Desire, Action - the advertising model.'),
      Flashcard('What is a balanced diet?',
          'A diet with all nutrients in the correct proportions for the person\'s age, '
              'gender and activity level.'),
      Flashcard('Three elements of design',
          'Line, shape, colour, texture, space, form (choose any three).'),
      Flashcard('What is a cost price?',
          'The total cost of making or buying a product before a profit margin is added.'),
      Flashcard('Food safety temperatures',
          'Keep cold food below 4 degrees C and reheat to at least 70 degrees C.'),
      Flashcard('What is the difference between needs and wants?',
          'Needs are essential for survival and wellbeing; wants improve comfort or status.'),
    ],
    formulaSheet: [
      'Selling price = cost price + (cost price x profit %).',
      'Profit = selling price - cost price.',
      'Unit cost = total cost / number of units.',
      'BMI = mass in kg / (height in m)^2.',
      'Budget: fixed expenses + variable expenses = total expenses; '
          'income - expenses = surplus or deficit.',
    ],
  );

  static const subjects = [english, mathsLit, tourism, consumer];

  static SubjectSpec? subject(String id) {
    for (final s in subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  static SubjectSpec subjectOrThrow(String id) {
    final s = subject(id);
    if (s == null) throw ArgumentError('Unknown subject id: $id');
    return s;
  }

  static PaperSpec? paper(String subjectId, int number) {
    return subject(subjectId)?.paper(number);
  }

  static String subjectName(String id) => subject(id)?.name ?? 'Unknown subject';

  /// Format rules (allowed and banned question types and formats) for one paper.
  static PaperFormatRules? paperFormatRules(String subjectId, int paperNumber) {
    return PaperFormatRules.forSubjectPaper(subjectId, paperNumber);
  }

  /// Alias used by some callers.
  static PaperFormatRules? formatRules(String subjectId, int paperNumber) =>
      paperFormatRules(subjectId, paperNumber);

  static String difficulties = 'Standard';

  static const difficultyOptions = ['Easy', 'Standard', 'Challenge'];
}


/// Allowed and banned question types and formats for one subject and paper.
///
/// `allowedTypes` lists the types that may appear. `bannedTypes` lists the
/// types that must never appear. `bannedFormats` lists formats such as
/// `table` or `matching` that must never appear.
class PaperFormatRules {
  const PaperFormatRules({
    required this.subjectId,
    required this.paperNumber,
    this.allowedTypes = const <QuestionType>{},
    this.bannedTypes = const <QuestionType>{},
    this.allowedFormats = const <String>{},
    this.bannedFormats = const <String>{},
    this.notes = '',
  });

  final String subjectId;
  final int paperNumber;
  final Set<QuestionType> allowedTypes;
  final Set<QuestionType> bannedTypes;
  final Set<String> allowedFormats;
  final Set<String> bannedFormats;
  final String notes;

  bool allowsType(QuestionType type) =>
      !bannedTypes.contains(type) &&
      (allowedTypes.isEmpty || allowedTypes.contains(type));

  bool bansType(QuestionType type) => bannedTypes.contains(type);

  bool allowsFormat(String format) =>
      !bannedFormats.contains(format.toLowerCase()) &&
      (allowedFormats.isEmpty || allowedFormats.contains(format.toLowerCase()));

  static PaperFormatRules? forSubjectPaper(String subjectId, int paperNumber) {
    final key = '$subjectId|$paperNumber';
    return _rules[key];
  }

  static PaperFormatRules? forPaper(String subjectId, int paperNumber) =>
      forSubjectPaper(subjectId, paperNumber);

  static PaperFormatRules? of(String subjectId, int paperNumber) =>
      forSubjectPaper(subjectId, paperNumber);

  static const Map<String, PaperFormatRules> _rules = {
    // English Home Language
    'english|1': PaperFormatRules(
      subjectId: 'english',
      paperNumber: 1,
      allowedTypes: {QuestionType.shortAnswer, QuestionType.structured},
      bannedTypes: {QuestionType.mcq, QuestionType.dataResponse, QuestionType.essay},
      bannedFormats: {'table', 'matching', 'mcq'},
      notes: 'Short written answers plus one longer piece. No MCQ, tables or matching columns.',
    ),
    'english|2': PaperFormatRules(
      subjectId: 'english',
      paperNumber: 2,
      allowedTypes: {QuestionType.shortAnswer, QuestionType.structured, QuestionType.essay, QuestionType.dataResponse},
      bannedTypes: {QuestionType.mcq},
      bannedFormats: {'mcq'},
    ),
    'english|3': PaperFormatRules(
      subjectId: 'english',
      paperNumber: 3,
      allowedTypes: {QuestionType.essay},
      bannedTypes: {QuestionType.mcq, QuestionType.shortAnswer, QuestionType.structured, QuestionType.dataResponse},
      bannedFormats: {'mcq', 'table', 'matching'},
    ),
    // Mathematical Literacy
    'maths_lit|1': PaperFormatRules(
      subjectId: 'maths_lit',
      paperNumber: 1,
      allowedTypes: {QuestionType.mcq, QuestionType.shortAnswer, QuestionType.structured, QuestionType.dataResponse},
      bannedTypes: {QuestionType.essay},
      bannedFormats: {'essay'},
    ),
    'maths_lit|2': PaperFormatRules(
      subjectId: 'maths_lit',
      paperNumber: 2,
      allowedTypes: {QuestionType.mcq, QuestionType.shortAnswer, QuestionType.structured, QuestionType.dataResponse},
      bannedTypes: {QuestionType.essay},
      bannedFormats: {'essay'},
    ),
    // Tourism
    'tourism|1': PaperFormatRules(
      subjectId: 'tourism',
      paperNumber: 1,
      allowedTypes: {QuestionType.mcq, QuestionType.shortAnswer, QuestionType.structured, QuestionType.dataResponse},
      bannedTypes: {QuestionType.essay},
    ),
    'tourism|2': PaperFormatRules(
      subjectId: 'tourism',
      paperNumber: 2,
      allowedTypes: {QuestionType.structured, QuestionType.dataResponse, QuestionType.essay},
      bannedTypes: {QuestionType.mcq},
      bannedFormats: {'mcq'},
    ),
    // Consumer Studies
    'consumer|1': PaperFormatRules(
      subjectId: 'consumer',
      paperNumber: 1,
      allowedTypes: {QuestionType.mcq, QuestionType.shortAnswer, QuestionType.structured, QuestionType.dataResponse, QuestionType.essay},
    ),
    'consumer|2': PaperFormatRules(
      subjectId: 'consumer',
      paperNumber: 2,
      allowedTypes: {QuestionType.structured, QuestionType.dataResponse, QuestionType.essay},
      bannedTypes: {QuestionType.mcq},
      bannedFormats: {'mcq'},
    ),
  };
}
