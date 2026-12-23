import 'models.dart';
import 'sample_papers_b.dart';

/// Built-in sample papers. They work with no AI key and use the official CAPS
/// mark totals and durations.
List<Paper> buildSamplePapers() => [
      englishPaper1(),
      mathsLitPaper1(),
      tourismPaper1(),
      consumerStudiesPaper1(),
    ];

int _now() => DateTime.now().millisecondsSinceEpoch;

Paper englishPaper1() {
  const passage = '''THE 4:45 LIGHT

[1] The alarm sounds at four, but Nomsa is already awake. She lies still for a moment, listening to the hush of Khayelitsha before the taxis start their growling. On the wall above her bed, a hand-drawn calendar counts down: forty-one days until the first Matric paper.

[2] By half past four she is at the rank. The morning is cold enough to make her breath visible, and she folds her arms into her blazer while she waits. Around her, the rank is a small city of its own: vendors balancing crates of bananas, a man calling out destinations as if he were singing, the smell of boerewors from a corner stall where the gas burner hisses like a small, impatient animal.

[3] The taxi fills quickly. A woman in a nurse's uniform falls asleep within seconds, her head bobbing gently against the window. Next to Nomsa, a boy in her grade flips through a chemistry textbook with the furious concentration of someone hoping that the pages will do the remembering for him. Nobody speaks much. The engine hums; the taxi slips onto the highway and the city opens up ahead, orange under the streetlights.

[4] Nomsa opens her English folder. Her teacher, Mrs Dlamini, once said that a poem is a way of paying attention. Nomsa did not understand this at the time; she thought poems were puzzles designed to make learners feel foolish. Now, with the lights of the highway sliding past, she reads the same lines and feels them land squarely in her chest. She underlines "light" twice.

[5] The study programme starts at half past five in a borrowed classroom that still smells of chalk from the week before. There are eleven learners, two heaters and a kettle that works if you hit it with the palm of your hand. Their tutor, a student teacher from the university, arrives with a stack of past papers that she has cut up and stapled into booklets. "The exam does not care how tired you are," she says, smiling. "It only asks what you know."

[6] For two hours they work through questions, arguing over a summary, laughing at Nomsa's mock summary that ends up longer than the original text. The heater coughs and dies. Nobody gets up.

[7] When the sun finally comes up, the classroom window turns into a sheet of gold. Nomsa thinks of the calendar on her wall, and of the forty-one squares that will soon be crossed out one by one. She has no idea what the future holds. But she knows this: the light arrives every morning, at exactly the same time, whether or not anyone has the courage to travel towards it.''';

  const summaryText = '''Every year South African schools send thousands of tonnes of waste to landfill sites. Much of it is single-use packaging from tuckshops: chip packets, cool-drink bottles, straws and cling-wrapped sandwiches. Learners buy these snacks because they are cheap and quick, and because the tuckshop is right there on the school grounds.

The problem is not only the packaging itself. Most schools have no separate bins for recyclable material, so plastic and food waste are thrown together. In addition, few learners have been taught how to sort waste, and many believe that one bottle makes no difference. Eco-friendly alternatives such as paper straws and reusable containers cost more, which makes tuckshop owners unwilling to change.

There are solutions. A tuckshop committee can agree to stock reusable water bottles and fruit instead of wrapped sweets. Schools can place clearly marked recycling bins near every block and ask the geography or life sciences department to run a short waste-awareness campaign each term. Finally, a school can start a small recycling collection run with a local buyer, which turns waste into income for the school fund.''';

  const languageContext = '''Read the following sentences and answer the questions that follow.

A. Mrs Dlamini said, "A poem is a way of paying attention."
B. The tutor handed out the past papers.
C. Although the heater coughed and died, nobody got up.
D. The stack of past papers were on the desk.
E. Nomsa was tired. She kept working.
F. the tutor said the exam does not care how tired you are
G. The city opens up ahead, orange under the streetlights.
H. "You are between jobs," the manager said gently.
I. The tutor spoke ____ (calm) to the class.
J. The nurse said that she was tired.
K. Text message: "hey gals dnt 4get 2 bring ur past pprs 2moro k? thx"
L. She told her mother that she was tired.''';

  return Paper(
    id: 'sample-english-p1',
    subjectId: 'english',
    paperNumber: 1,
    title: 'English Home Language Paper 1: Language in Context (Sample)',
    year: 2025,
    session: 'November',
    difficulty: 'Standard',
    durationMinutes: 120,
    totalMarks: 70,
    isSample: true,
    status: 'approved',
    createdAtMs: _now(),
    sections: [
      PaperSection(
        id: 'ehl1-a',
        title: 'Section A: Comprehension',
        instructions: 'Read the passage below and answer all the questions. '
            'Answer in full sentences unless the question says otherwise.\n\n$passage',
        questions: [
          QuestionItem(
            id: 'ehl1-1',
            number: '1.1',
            prompt: 'Refer to paragraph 1. Explain why the writer describes the taxis as "growling".',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'The taxis are noisy and rough-sounding like an animal.',
              rubric: [
                'It is a personification / metaphor comparing the taxis to an animal (1)',
                'It suggests noise and roughness early in the morning / creates an uneasy atmosphere (1)',
              ],
              cognitiveLevel: 'Comprehension',
              topic: 'Comprehension',
            ),
          ),
          QuestionItem(
            id: 'ehl1-2',
            number: '1.2',
            prompt: 'Refer to paragraph 2. What impression of the taxi rank does the writer create? '
                'Substantiate your answer with TWO details from the paragraph.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'The rank is busy, lively and full of activity; it feels like a community in itself.',
              rubric: [
                'Impression: busy / lively / crowded / self-contained (1)',
                'Any one detail from the list of vendors, the calling man, the boerewors smell / burner (1)',
                'A second detail or the phrase "small city of its own" (1)',
              ],
              cognitiveLevel: 'Analysis',
              topic: 'Comprehension',
            ),
          ),
          QuestionItem(
            id: 'ehl1-3',
            number: '1.3',
            prompt: 'Refer to paragraph 3. Explain what the writer means by "the furious concentration '
                'of someone hoping that the pages will do the remembering for him".',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'The boy is reading very hard and urgently because he is worried that he does '
                  'not know the work and hopes the book will save him.',
              rubric: [
                'He is studying with extreme effort / panic (1)',
                'He is anxious about the exam and under-prepared (1)',
                'The image suggests he hopes to absorb the content without having to understand it (1)',
              ],
              cognitiveLevel: 'Inference',
              topic: 'Comprehension',
            ),
          ),
          QuestionItem(
            id: 'ehl1-4',
            number: '1.4',
            prompt: 'Refer to paragraph 4. How does the image "feels them land squarely in her chest" '
                'affect the meaning of the sentence?',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'It shows that the poem now affects her physically and emotionally.',
              rubric: [
                'Shows the poem has a strong emotional impact (1)',
                'It is physical ("chest") which makes the feeling concrete (1)',
                'It suggests she now understands / the meaning is direct and personal (1)',
              ],
              cognitiveLevel: 'Analysis',
              topic: 'Comprehension',
            ),
          ),
          QuestionItem(
            id: 'ehl1-5',
            number: '1.5',
            prompt: 'Identify the tone of paragraph 7. Quote ONE word or phrase to support your answer.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Hopeful / reflective / determined.',
              rubric: [
                'Correct tone: hopeful / reflective / determined (1)',
                'Suitable quote: "sheet of gold" / "light arrives every morning" / "courage to travel towards it" (1)',
                'Explanation of how the quote links to the tone (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Comprehension',
            ),
          ),
          QuestionItem(
            id: 'ehl1-6',
            number: '1.6',
            prompt: 'Discuss the significance of the title "The 4:45 Light" in the context of the whole passage.',
            marks: 4,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'The title refers to the early morning when Nomsa travels and to the light of dawn '
                  'that symbolises hope, opportunity and the new day.',
              rubric: [
                'Literal meaning: the early morning taxi trip, the light before sunrise / sunrise (1)',
                'Figurative meaning: light = hope, education, a better future (1)',
                'Links to the ending: light arrives every morning for those who travel towards it (1)',
                'Links to Nomsa\'s attitude and the title as a theme of persistence (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Comprehension',
            ),
          ),
          QuestionItem(
            id: 'ehl1-7',
            number: '1.7',
            prompt: 'Refer to paragraph 2. Identify ONE figure of speech and explain its effectiveness.',
            marks: 4,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Simile, personification or metaphor, for example "the gas burner hisses like a small, '
                  'impatient animal".',
              rubric: [
                'Correct identification of the figure of speech, e.g. simile (1)',
                'Correct quote (1)',
                'Explains what is compared and the sound/feeling it creates (1)',
                'Comment on effectiveness: brings the rank to life / appeals to hearing (1)',
              ],
              cognitiveLevel: 'Analysis',
              topic: 'Comprehension',
            ),
          ),
          QuestionItem(
            id: 'ehl1-8',
            number: '1.8',
            prompt: 'Give a synonym for each word as it is used in the passage.\n'
                '(a) "hush" (paragraph 1)\n(b) "furious" (paragraph 3)',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '(a) quiet / silence / stillness. (b) intense / frantic / desperate.',
              rubric: [
                '(a) quiet / silence / calm / stillness (1)',
                '(b) intense / extreme / frantic / fierce (not "angry") (1)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Comprehension',
            ),
          ),
          QuestionItem(
            id: 'ehl1-9',
            number: '1.9',
            prompt: 'What can the reader infer about the tutor from paragraph 5? Give TWO points.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'She is dedicated and practical, and she believes in hard work and preparation.',
              rubric: [
                'She is dedicated / prepared / caring (1)',
                'She gives up her time to help learners before school (1)',
                'She is firm and realistic about the exam, but kind ("smiling") (1)',
              ],
              cognitiveLevel: 'Inference',
              topic: 'Comprehension',
            ),
          ),
          QuestionItem(
            id: 'ehl1-10',
            number: '1.10',
            prompt: 'Explain how the contrast between paragraph 3 and paragraph 7 supports the theme of the passage.',
            marks: 3,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'The dark, sleepy taxi trip changes into the golden classroom morning, showing that '
                  'effort during a difficult journey leads to hope.',
              rubric: [
                'Paragraph 3: dark / cold / tired / silent (1)',
                'Paragraph 7: golden / bright / hopeful (1)',
                'Links to theme: persistence and sacrifice lead to hope, opportunity and a better future (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Comprehension',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'ehl1-b',
        title: 'Section B: Summary',
        instructions: 'Read the text below and summarise it in your own words.\n\n$summaryText',
        questions: [
          QuestionItem(
            id: 'ehl1-11',
            number: '2.1',
            prompt: 'Summarise, in SEVEN points, the problems caused by single-use packaging at schools '
                'and the solutions that the writer suggests. Use your own words as far as possible. '
                'Write your answer in ONE paragraph of about 90-110 words.',
            marks: 10,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: 'Problems: (1) schools dump thousands of tonnes of waste (2) most waste is '
                  'single-use tuckshop packaging (3) learners buy it because it is cheap and fast '
                  '(4) schools lack separate recycling bins (5) learners are not taught to sort waste / '
                  'think one bottle does not matter (6) eco-friendly choices cost more, so owners resist. '
                  'Solutions: (7) tuckshop committee stocks reusable bottles and fruit, (8) marked recycling '
                  'bins and a termly awareness campaign, (9) recycling collection run that raises school funds. '
                  'Any SEVEN.',
              rubric: [
                '7 points, 1 mark each: any seven of the points listed (7)',
                'Own words / paraphrase, not copied (2)',
                'One paragraph of 90-110 words, correct language (1)',
              ],
              cognitiveLevel: 'Comprehension',
              topic: 'Summary',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'ehl1-c',
        title: 'Section C: Language structures and conventions',
        instructions: languageContext,
        questions: [
          QuestionItem(
            id: 'ehl1-12',
            number: '3.1',
            prompt: 'Rewrite sentence A in reported (indirect) speech. Begin: Mrs Dlamini said that...',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Mrs Dlamini said that a poem was a way of paying attention.',
              rubric: [
                'Correct opening: "Mrs Dlamini said that..." (1)',
                'Pronoun/tense change: "a poem" kept, "is" becomes "was" (1)',
                'Full sentence, correct punctuation (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Language structures',
            ),
          ),
          QuestionItem(
            id: 'ehl1-13',
            number: '3.2',
            prompt: 'Rewrite sentence B in the passive voice.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'The past papers were handed out by the tutor.',
              rubric: [
                'The past papers were handed out (1)',
                'by the tutor (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Language structures',
            ),
          ),
          QuestionItem(
            id: 'ehl1-14',
            number: '3.3',
            prompt: 'Name the type of sentence in sentence C and give ONE reason for your answer.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Complex sentence.',
              rubric: [
                'Complex (1)',
                'Reason: it has a subordinate clause ("Although the heater coughed and died") '
                    'and an independent clause (1)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Language structures',
            ),
          ),
          QuestionItem(
            id: 'ehl1-15',
            number: '3.4',
            prompt: 'Sentence D contains an error in concord. Rewrite the sentence correctly.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'The stack of past papers was on the desk.',
              rubric: [
                '"was" instead of "were" (1)',
                'Correctly written full sentence (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Language structures',
            ),
          ),
          QuestionItem(
            id: 'ehl1-16',
            number: '3.5',
            prompt: 'Combine sentences E into ONE complex sentence.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Although Nomsa was tired, she kept working. / Nomsa kept working although she was tired.',
              rubric: [
                'Correct conjunction such as "although" / "even though" / "but" (1)',
                'Correct complex sentence structure and punctuation (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Language structures',
            ),
          ),
          QuestionItem(
            id: 'ehl1-17',
            number: '3.6',
            prompt: 'Punctuate sentence F correctly.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'The tutor said, "The exam does not care how tired you are."',
              rubric: [
                'Capital letter at the start of the reported clause (1)',
                'Comma before the opening quotation mark (1)',
                'Correct quotation marks and full stop (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Language structures',
            ),
          ),
          QuestionItem(
            id: 'ehl1-18',
            number: '3.7',
            prompt: 'Identify the figure of speech in sentence G and explain its effect.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Personification / metaphor: the city opens up, suggesting possibility.',
              rubric: [
                'Personification or metaphor (1)',
                'The city is given the human action of "opening up" (1)',
                'Effect: the city seems full of opportunity and promise (1)',
              ],
              cognitiveLevel: 'Analysis',
              topic: 'Language structures',
            ),
          ),
          QuestionItem(
            id: 'ehl1-19',
            number: '3.8',
            prompt: 'In sentence H, the manager uses a euphemism. What is a euphemism? Choose the correct answer.'
                '\nA. A word that imitates a sound\nB. A mild word used instead of a harsh one\n'
                'C. An exaggeration for effect\nD. A comparison using "like" or "as"',
            marks: 2,
            type: QuestionType.mcq,
            options: [
              'A word that imitates a sound',
              'A mild word used instead of a harsh one',
              'An exaggeration for effect',
              'A comparison using "like" or "as"',
            ],
            correctIndex: 1,
            memo: MemoItem(
              answer: 'B: "Between jobs" is a mild way of saying "unemployed".',
              rubric: ['B (2). No part marks.'],
              cognitiveLevel: 'Knowledge',
              topic: 'Language structures',
            ),
          ),
          QuestionItem(
            id: 'ehl1-20',
            number: '3.9',
            prompt: 'Give the correct form of the word in brackets in sentence I.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'calmly (adverb modifies "spoke").',
              rubric: ['"calmly" (2).'],
              cognitiveLevel: 'Application',
              topic: 'Language structures',
            ),
          ),
          QuestionItem(
            id: 'ehl1-21',
            number: '3.10',
            prompt: 'Rewrite sentence J in direct speech.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'The nurse said, "I am tired."',
              rubric: [
                'Quote marks and colon/comma correctly placed (1)',
                '"I am tired" / "I am exhausted" (1)',
                'Capital letter, full stop inside the quotation marks (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Language structures',
            ),
          ),
          QuestionItem(
            id: 'ehl1-22',
            number: '3.11',
            prompt: 'Study the text message in sentence K.\n(a) Rewrite it in formal Standard English (2)'
                '\n(b) Name the register used in the original message (1)'
                '\n(c) Give ONE reason why learners should avoid this register in formal writing (1)',
            marks: 4,
            type: QuestionType.structured,
            memo: MemoItem(
              answer: '(a) Hey girls, do not forget to bring your past papers tomorrow, okay? Thank you.'
                  '\n(b) Informal / colloquial / SMS language.'
                  '\n(c) It uses abbreviations and slang that are not accepted in formal writing and '
                  'can create confusion for the reader.',
              rubric: [
                '(a) "do not forget" expanded (1); "bring your past papers tomorrow" and "okay" spelled out (1)',
                '(b) Informal / SMS / colloquial register (1)',
                '(c) Any valid reason: inappropriate for formal audience / unclear / abbreviations are not standard (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Language structures',
            ),
          ),
          QuestionItem(
            id: 'ehl1-23',
            number: '3.12',
            prompt: 'Sentence L is ambiguous. Explain the two possible meanings.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'It is unclear whether the mother or the daughter is tired ("she" could refer to either).',
              rubric: [
                'Meaning 1: the mother is tired (1)',
                'Meaning 2: the daughter is tired (1)',
              ],
              cognitiveLevel: 'Analysis',
              topic: 'Language structures',
            ),
          ),
        ],
      ),
    ],
  );
}

Paper mathsLitPaper1() {
  const payslipContext = '''Thabo works as a warehouse supervisor. His monthly payslip for February shows:

Gross salary: R18 500,00
PAYE: R1 845,00
UIF: 1% of gross salary
Pension: 7,5% of gross salary
Medical aid: R1 250,00

His monthly budget for the same month:

| Item | Amount |
| Rent | R4 500 |
| Groceries | R3 200 |
| Transport | R1 500 |
| Electricity | R750 |
| Airtime | R350 |
| Toiletries | R400 |
| Savings | R1 500 |''';

  const scoresText = 'The percentages of 15 learners in a Mathematical Literacy test are: '
      '62; 45; 78; 88; 55; 71; 63; 90; 48; 75; 82; 59; 67; 71; 80.';

  const financeContext = '''Thandi wants to buy a smartphone with a cash price of R14 999.
Option A (cash): pay the full price now.
Option B (hire purchase): 15% deposit, and the balance is financed over 24 months at 12% simple interest per year.

She also has R5 000 to invest at 7,5% per year, compounded annually, for 3 years.
At the school fete there are 250 raffle tickets. Thandi buys 5 tickets.
The cellphone shop gives scratch cards: 20 cards in total, 3 say "Free airtime",
7 say "Discount" and 10 say "Try again".''';

  return Paper(
    id: 'sample-maths-lit-p1',
    subjectId: 'maths_lit',
    paperNumber: 1,
    title: 'Mathematical Literacy Paper 1: Finance, Data and Probability (Sample)',
    year: 2025,
    session: 'November',
    difficulty: 'Standard',
    durationMinutes: 180,
    totalMarks: 150,
    isSample: true,
    status: 'approved',
    createdAtMs: _now(),
    sections: [
      PaperSection(
        id: 'mlit1-q1',
        title: 'Question 1: Short contexts (Level 1)',
        instructions: 'Answer all questions. Show all calculations. Round money to two decimal places.',
        questions: [
          QuestionItem(
            id: 'mlit1-1',
            number: '1.1',
            prompt: 'A tablet is advertised at R2 875 including 15% VAT. Calculate the VAT amount.',
            marks: 5,
            type: QuestionType.shortAnswer,
            table: [
              ['Item', 'Price (VAT incl.)'],
              ['Tablet', 'R2 875,00'],
              ['VAT rate', '15%'],
            ],
            memo: MemoItem(
              answer: 'VAT = R2 875 x 15/115 = R375,00.',
              rubric: [
                'VAT fraction 15/115 or 115% = R2 875 (2)',
                'VAT = 2 875 x 15 / 115 (1)',
                'Answer R375,00 (2)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-2',
            number: '1.2',
            prompt: 'School fees increased from R1 200 to R1 314 per month. Calculate the percentage increase.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Increase = R114. Percentage increase = 114/1 200 x 100 = 9,5%.',
              rubric: [
                'Increase = 1 314 - 1 200 = R114 (2)',
                'Percentage = 114 / 1 200 x 100 (1)',
                'Answer 9,5% (2)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Income and expenditure',
            ),
          ),
          QuestionItem(
            id: 'mlit1-3',
            number: '1.3',
            prompt: 'A bag has 5 red, 3 blue and 2 green sweets. One sweet is taken at random. '
                'Calculate the probability that it is blue. Write your answer as a fraction and as a percentage.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'P(blue) = 3/10 = 0,3 = 30%.',
              rubric: [
                'Total sweets = 10 (1)',
                'Fraction 3/10 (2)',
                'Percentage 30% (2)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Probability',
            ),
          ),
          QuestionItem(
            id: 'mlit1-4',
            number: '1.4',
            prompt: 'A bank account has a balance of R4 250,00. A debit of R1 180,00 and a credit of '
                'R900,00 are processed. Calculate the new balance.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R4 250 - R1 180 + R900 = R3 970,00.',
              rubric: [
                'Subtract debit: 4 250 - 1 180 = 3 070 (2)',
                'Add credit: 3 070 + 900 (1)',
                'Answer R3 970,00 (2)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-5',
            number: '1.5',
            prompt: 'A 3 kg box of washing powder costs R89,97. A 2 kg box costs R64,99. '
                'Which box is cheaper per kilogram? Show all calculations.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '3 kg: R89,97 / 3 = R29,99 per kg. 2 kg: R64,99 / 2 = R32,50 per kg. The 3 kg box is cheaper.',
              rubric: [
                '3 kg: 89,97 / 3 = R29,99 (2)',
                '2 kg: 64,99 / 2 = R32,50 (2)',
                'Conclusion: the 3 kg box is cheaper per kg (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Income and expenditure',
            ),
          ),
          QuestionItem(
            id: 'mlit1-6',
            number: '1.6',
            prompt: 'Convert 2,5 hours to hours and minutes.',
            marks: 5,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '0,5 x 60 = 30 minutes, so 2 hours 30 minutes.',
              rubric: [
                '0,5 hour x 60 (2)',
                '30 minutes (2)',
                '2 hours 30 minutes (1)',
              ],
              cognitiveLevel: 'Knowledge',
              topic: 'Time and temperature',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'mlit1-q2',
        title: 'Question 2: Financial documents and budgeting',
        instructions: 'Study the payslip and budget of Thabo below and answer the questions.\n\n$payslipContext',
        questions: [
          QuestionItem(
            id: 'mlit1-7',
            number: '2.1',
            prompt: 'Calculate Thabo\'s UIF deduction for the month.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'UIF = 1% x R18 500 = R185,00.',
              rubric: ['1% x 18 500 (1)', 'R185,00 (1)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-8',
            number: '2.2',
            prompt: 'Calculate Thabo\'s pension deduction for the month.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Pension = 7,5% x R18 500 = R1 387,50.',
              rubric: ['7,5% x 18 500 (1)', 'R1 387,50 (1)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-9',
            number: '2.3',
            prompt: 'Calculate the total deductions for the month.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R1 845 + R185 + R1 387,50 + R1 250 = R4 667,50.',
              rubric: [
                'Adds all four deductions (2)',
                'Answer R4 667,50 (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-10',
            number: '2.4',
            prompt: 'Calculate Thabo\'s net salary.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R18 500 - R4 667,50 = R13 832,50.',
              rubric: ['Gross - deductions (1)', 'R13 832,50 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-11',
            number: '2.5',
            prompt: 'Calculate Thabo\'s annual gross salary.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R18 500 x 12 = R222 000,00.',
              rubric: ['x 12 (1)', 'R222 000 (1)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-12',
            number: '2.6',
            prompt: 'Show that the annual PAYE deducted from Thabo\'s salary is R22 140.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R1 845 x 12 = R22 140.',
              rubric: ['1 845 x 12 (1)', 'R22 140 (1)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-13',
            number: '2.7',
            prompt: 'Thabo\'s annual tax before rebate is R39 375. Use the annual PAYE to calculate his rebate.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Rebate = R39 375 - R22 140 = R17 235.',
              rubric: ['Subtract (2)', 'R17 235 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-14',
            number: '2.8',
            prompt: 'Calculate the medical aid as a percentage of Thabo\'s gross salary.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '1 250 / 18 500 x 100 = 6,756...% = 6,76%.',
              rubric: ['1 250 / 18 500 x 100 (2)', '6,76% (1)'],
              cognitiveLevel: 'Application',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-15',
            number: '2.9',
            prompt: 'Write the ratio of PAYE to UIF in its simplest form.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '1 845 : 185 = 369 : 37.',
              rubric: [
                'Ratio 1 845 : 185 (1)',
                'Divide both by 5: 369 : 37 (1)',
                'Simplified, no common factor (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-16',
            number: '2.10',
            prompt: 'Use the budget table to calculate Thabo\'s total monthly expenses and state whether '
                'he has a surplus or a deficit. Show the amount.',
            marks: 5,
            type: QuestionType.dataResponse,
            memo: MemoItem(
              answer: 'Total = R4 500 + R3 200 + R1 500 + R750 + R350 + R400 + R1 500 = R12 200. '
                  'Surplus = R13 832,50 - R12 200 = R1 632,50.',
              rubric: [
                'Correct sum of the seven items (3)',
                'R12 200 (1)',
                'Surplus R1 632,50 / states surplus (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Budgets',
            ),
          ),
          QuestionItem(
            id: 'mlit1-17',
            number: '2.11',
            prompt: 'Thabo\'s rent increases by 6,5% next month. Calculate the new rent.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R4 500 x 1,065 = R4 792,50.',
              rubric: ['4 500 x 6,5% = 292,50 or x 1,065 (2)', 'R4 792,50 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Budgets',
            ),
          ),
          QuestionItem(
            id: 'mlit1-18',
            number: '2.12',
            prompt: 'If the rent increases as in 2.11 and all other expenses stay the same, calculate '
                'Thabo\'s new surplus.',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'New total = R12 200 + R292,50 = R12 492,50. New surplus = R13 832,50 - R12 492,50 = R1 340,00.',
              rubric: [
                'New total R12 492,50 (2)',
                'Subtract from net salary (1)',
                'R1 340,00 (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Budgets',
            ),
          ),
          QuestionItem(
            id: 'mlit1-19',
            number: '2.13',
            prompt: 'Explain the difference between gross salary and net salary.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Gross salary is the total earned before deductions; net salary (take-home pay) is '
                  'what remains after deductions.',
              rubric: ['Gross = before deductions (1)', 'Net = after deductions (1)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-20',
            number: '2.14',
            prompt: 'Give ONE reason why UIF is important for a worker.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'It provides short-term income if the worker loses their job or takes maternity leave.',
              rubric: ['Any valid benefit, e.g. income when unemployed (1)', 'Clear explanation (1)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Financial documents',
            ),
          ),
          QuestionItem(
            id: 'mlit1-21',
            number: '2.15',
            prompt: 'Name ONE variable expense in Thabo\'s budget and explain why it is variable.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Electricity (or groceries / transport / airtime / toiletries). The amount changes '
                  'from month to month because usage changes.',
              rubric: ['Correct item (1)', 'Reason: amount changes each month (1)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Budgets',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'mlit1-q3',
        title: 'Question 3: Data handling',
        instructions: 'Study the test scores of 15 learners and answer the questions.\n\n$scoresText',
        questions: [
          QuestionItem(
            id: 'mlit1-22',
            number: '3.1',
            prompt: 'Arrange the scores in ascending order.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '45; 48; 55; 59; 62; 63; 67; 71; 71; 75; 78; 80; 82; 88; 90.',
              rubric: ['All 15 values correct and ordered (2); one error (1)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-23',
            number: '3.2',
            prompt: 'Calculate the mean score. Round to one decimal place.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Sum = 1 034. Mean = 1 034 / 15 = 68,933... = 68,9%.',
              rubric: ['Sum = 1 034 (1)', 'Divide by 15 (1)', '68,9% (1)'],
              cognitiveLevel: 'Application',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-24',
            number: '3.3',
            prompt: 'Determine the median score.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'The 8th value = 71%.',
              rubric: ['Middle (8th) value identified (1)', '71% (1)'],
              cognitiveLevel: 'Application',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-25',
            number: '3.4',
            prompt: 'Determine the mode.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '71% (it appears twice).',
              rubric: ['71% (2)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-26',
            number: '3.5',
            prompt: 'Calculate the range.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '90 - 45 = 45.',
              rubric: ['90 - 45 (1)', '45 (1)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-27',
            number: '3.6',
            prompt: 'Complete the frequency table for the intervals below by counting the scores.',
            marks: 4,
            type: QuestionType.dataResponse,
            table: [
              ['Interval (%)', 'Frequency'],
              ['40 - 49', ''],
              ['50 - 59', ''],
              ['60 - 69', ''],
              ['70 - 79', ''],
              ['80 - 89', ''],
              ['90 - 100', ''],
            ],
            memo: MemoItem(
              answer: '40-49: 2; 50-59: 2; 60-69: 3; 70-79: 3; 80-89: 4; 90-100: 1. Total = 15.',
              rubric: [
                'All six frequencies correct (4)',
                'One error (3); two errors (2); three errors (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-28',
            number: '3.7',
            prompt: 'Which measure of central tendency best represents the class? Give ONE reason.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'The median (71%), because it is not influenced by the lowest scores / outliers.',
              rubric: ['Names the median (1)', 'Reason about outliers (1)', 'Clear sentence (1)'],
              cognitiveLevel: 'Evaluation',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-29',
            number: '3.8',
            prompt: 'Calculate the percentage of learners who scored 70% or more.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '8 learners scored 70% or more. 8/15 x 100 = 53,33... = 53,3%.',
              rubric: ['Count 8 (1)', '8/15 x 100 (1)', '53,3% (1)'],
              cognitiveLevel: 'Application',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-30',
            number: '3.9',
            prompt: 'Calculate the probability that a learner chosen at random scored below 50%.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '2 learners scored below 50% (45 and 48). P = 2/15 = 0,133 = 13,3%.',
              rubric: ['2/15 (2)', '0,133 or 13,3% (1)'],
              cognitiveLevel: 'Application',
              topic: 'Probability',
            ),
          ),
          QuestionItem(
            id: 'mlit1-31',
            number: '3.10',
            prompt: 'The school target is a class average of 75%. Did the class meet the target? '
                'Justify your answer with a calculation.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'No. The mean is 68,9% (and the median 71%), which is below 75%.',
              rubric: ['States No (1)', 'Uses mean 68,9% (1)', 'Comparison with 75% (1)'],
              cognitiveLevel: 'Evaluation',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-32',
            number: '3.11',
            prompt: 'The mode, median and mean are all close to 70%. What does the range of 45 tell '
                'the teacher about the class?',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'The results are spread out widely from 45% to 90%; some learners need much more support '
                  'while top learners need extension.',
              rubric: [
                'Recognises a wide spread (1)',
                'Links to learners at different levels / need for support and extension (1)',
                'Clear explanation (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-33',
            number: '3.12',
            prompt: 'How many percentage points must the lowest learner gain to reach the class mean? '
                'Round to the nearest whole number.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '68,9 - 45 = 23,9, which rounds to 24 percentage points.',
              rubric: ['68,9 - 45 (1)', '23,9 (1)', '24 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-34',
            number: '3.13',
            prompt: 'If every learner\'s score improved by 5 percentage points, calculate the new mean.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '68,9 + 5 = 73,9%.',
              rubric: ['Adds 5 (1)', '73,9% (1)'],
              cognitiveLevel: 'Application',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-35',
            number: '3.14',
            prompt: 'Explain why the mode is not useful for this data set.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Only one value (71) repeats, so the mode does not describe the typical learner well.',
              rubric: ['Only one repeat (1)', 'Does not represent the class (1)'],
              cognitiveLevel: 'Evaluation',
              topic: 'Data handling',
            ),
          ),
          QuestionItem(
            id: 'mlit1-36',
            number: '3.15',
            prompt: 'Give ONE practical suggestion to the teacher, based on the data, to raise the class average.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Any valid suggestion, e.g. targeted support for the five learners below 65% '
                  'using short daily drills.',
              rubric: [
                'Suggestion linked to the data (1)',
                'Realistic and specific (1)',
                'Clear explanation of the expected effect (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Data handling',
            ),
          ),
        ],
      ),
      PaperSection(
        id: 'mlit1-q4',
        title: 'Question 4: Finance and probability',
        instructions: 'Study the finance and probability information below and answer the questions.\n\n$financeContext',
        questions: [
          QuestionItem(
            id: 'mlit1-37',
            number: '4.1',
            prompt: 'Calculate the 15% deposit on the phone (Option B).',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R14 999 x 15% = R2 249,85.',
              rubric: ['15% of 14 999 (1)', 'R2 249,85 (1)'],
              cognitiveLevel: 'Knowledge',
              topic: 'Loans and investments',
            ),
          ),
          QuestionItem(
            id: 'mlit1-38',
            number: '4.2',
            prompt: 'Calculate the amount that is financed (the balance).',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R14 999 - R2 249,85 = R12 749,15.',
              rubric: ['Subtract deposit (1)', 'R12 749,15 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Loans and investments',
            ),
          ),
          QuestionItem(
            id: 'mlit1-39',
            number: '4.3',
            prompt: 'Calculate the total simple interest charged over the 24 months.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'SI = 12 749,15 x 0,12 x 2 = R3 059,80.',
              rubric: ['Use SI = P x r x t with t = 2 (2)', 'R3 059,80 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Loans and investments',
            ),
          ),
          QuestionItem(
            id: 'mlit1-40',
            number: '4.4',
            prompt: 'Calculate the monthly instalment.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: '(12 749,15 + 3 059,80) / 24 = 15 808,95 / 24 = R658,71 per month.',
              rubric: ['Add interest to balance (1)', 'Divide by 24 (1)', 'R658,71 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Loans and investments',
            ),
          ),
          QuestionItem(
            id: 'mlit1-41',
            number: '4.5',
            prompt: 'Calculate the total cost of Option B (deposit plus all 24 instalments).',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R2 249,85 + 24 x R658,71 = R2 249,85 + R15 809,04 = R18 058,89 '
                  '(accept R18 058,80 if the rounded instalment x 24 is used).',
              rubric: ['24 x instalment (1)', 'Add deposit (1)', 'Answer in range R18 058,80 - R18 058,89 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Loans and investments',
            ),
          ),
          QuestionItem(
            id: 'mlit1-42',
            number: '4.6',
            prompt: 'How much more does Thandi pay under hire purchase than if she pays cash?',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R18 058,89 - R14 999 = R3 059,89 (accept about R3 059,80 to R3 059,89).',
              rubric: ['Subtract cash price (1)', 'Answer about R3 059,89 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Loans and investments',
            ),
          ),
          QuestionItem(
            id: 'mlit1-43',
            number: '4.7',
            prompt: 'Calculate the value of Thandi\'s R5 000 investment after 3 years at 7,5% per year, '
                'compounded annually. Use A = P(1 + i)^n.',
            marks: 4,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'A = 5 000(1 + 0,075)^3 = 5 000 x 1,242296875 = R6 211,48.',
              rubric: [
                'Correct formula substitution with i = 0,075 and n = 3 (2)',
                '1,242296875 (1)',
                'R6 211,48 (1)',
              ],
              cognitiveLevel: 'Application',
              topic: 'Loans and investments',
            ),
          ),
          QuestionItem(
            id: 'mlit1-44',
            number: '4.8',
            prompt: 'Calculate the interest earned on the investment in 4.7.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R6 211,48 - R5 000 = R1 211,48.',
              rubric: ['Subtract (1)', 'R1 211,48 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Loans and investments',
            ),
          ),
          QuestionItem(
            id: 'mlit1-45',
            number: '4.9',
            prompt: 'Calculate the probability that Thandi wins the raffle. Write your answer as a '
                'simplified fraction and a percentage.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'P = 5/250 = 1/50 = 0,02 = 2%.',
              rubric: ['5/250 (1)', '1/50 (1)', '2% (1)'],
              cognitiveLevel: 'Application',
              topic: 'Probability',
            ),
          ),
          QuestionItem(
            id: 'mlit1-46',
            number: '4.10',
            prompt: 'Calculate the probability that a scratch card says "Discount". Write your answer '
                'as a decimal and a percentage.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'P = 7/20 = 0,35 = 35%.',
              rubric: ['7/20 (1)', '0,35 (1)', '35% (1)'],
              cognitiveLevel: 'Application',
              topic: 'Probability',
            ),
          ),
          QuestionItem(
            id: 'mlit1-47',
            number: '4.11',
            prompt: 'Calculate the probability that a scratch card does NOT say "Try again".',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'P(not "Try again") = 10/20 = 0,5 = 50%.',
              rubric: ['10/20 (1)', '0,5 / 50% (1)'],
              cognitiveLevel: 'Application',
              topic: 'Probability',
            ),
          ),
          QuestionItem(
            id: 'mlit1-48',
            number: '4.12',
            prompt: 'Is hire purchase a good idea for Thandi? Give ONE reason with a figure from your '
                'calculations.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'Any reasoned answer. Example: No, because she pays R3 059,89 more than the cash '
                  'price for the same phone.',
              rubric: [
                'Clear yes/no or balanced judgement (1)',
                'Figure from the calculations (1)',
                'Reason explained (1)',
              ],
              cognitiveLevel: 'Evaluation',
              topic: 'Loans and investments',
            ),
          ),
          QuestionItem(
            id: 'mlit1-49',
            number: '4.13',
            prompt: 'The cash price of the phone increases by 5,2% next year because of inflation. '
                'Calculate the new cash price.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R14 999 x 1,052 = R15 778,95.',
              rubric: ['Multiply by 1,052 (2)', 'R15 778,95 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Loans and investments',
            ),
          ),
          QuestionItem(
            id: 'mlit1-50',
            number: '4.14',
            prompt: 'Instead of buying on credit, Thandi saves R700 per month for 24 months. '
                'Calculate the total saved and state whether she can then buy the phone for cash.',
            marks: 3,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R700 x 24 = R16 800. Yes, R16 800 is more than the cash price of R14 999.',
              rubric: ['700 x 24 (1)', 'R16 800 (1)', 'Conclusion: yes, enough for cash price (1)'],
              cognitiveLevel: 'Evaluation',
              topic: 'Loans and investments',
            ),
          ),
          QuestionItem(
            id: 'mlit1-51',
            number: '4.15',
            prompt: 'Calculate the simple interest on the financed amount for ONE year at 12% per year.',
            marks: 2,
            type: QuestionType.shortAnswer,
            memo: MemoItem(
              answer: 'R12 749,15 x 0,12 = R1 529,90.',
              rubric: ['Multiply by 0,12 (1)', 'R1 529,90 (1)'],
              cognitiveLevel: 'Application',
              topic: 'Loans and investments',
            ),
          ),
        ],
      ),
    ],
  );
}
