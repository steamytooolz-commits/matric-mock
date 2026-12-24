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

[4] Nomsa opens her English folder. Her teacher, Mrs Dlamini, once said that a poem is a way of paying attention. Nomsa did not understand this at the time; she thought poems were puzzles designed to make learners feel foolish. Now, with the lights of the highway sliding past, she reads the same lines and feels them land squarely in her chest. She underlines \"light\" twice.

[5] The study programme starts at half past five in a borrowed classroom that still smells of chalk from the week before. There are eleven learners, two heaters and a kettle that works if you hit it with the palm of your hand. Their tutor, a student teacher from the university, arrives with a stack of past papers that she has cut up and stapled into booklets. \"The exam does not care how tired you are,\" she says, smiling. \"It only asks what you know.\"

[6] For two hours they work through questions, arguing over a summary, laughing at Nomsa's mock summary that ends up longer than the original text. The heater coughs and dies. Nobody gets up.

[7] When the sun finally comes up, the classroom window turns into a sheet of gold. Nomsa thinks of the calendar on her wall, and of the forty-one squares that will soon be crossed out one by one. She has no idea what the future holds. But she knows this: the light arrives every morning, at exactly the same time, whether or not anyone has the courage to travel towards it.''';

  const summaryText = '''Every year South African schools send thousands of tonnes of waste to landfill sites. Much of it is single-use packaging from tuckshops: chip packets, cool-drink bottles, straws and cling-wrapped sandwiches. Learners buy these snacks because they are cheap and quick, and because the tuckshop is right there on the school grounds.

The problem is not only the packaging itself. Most schools have no separate bins for recyclable material, so plastic and food waste are thrown together. In addition, few learners have been taught how to sort waste, and many believe that one bottle makes no difference. Eco-friendly alternatives such as paper straws and reusable containers cost more, which makes tuckshop owners unwilling to change.

There are solutions. A tuckshop committee can agree to stock reusable water bottles and fruit instead of wrapped sweets. Schools can place clearly marked recycling bins near every block and ask the geography or life sciences department to run a short waste-awareness campaign each term. Finally, a school can start a small recycling collection run with a local buyer, which turns waste into income for the school fund.''';

  const languageContext = '''Read the following sentences and answer the questions that follow.

A. Mrs Dlamini said, \"A poem is a way of paying attention.\"
B. The tutor handed out the past papers.
C. Although the heater coughed and died, nobody got up.
D. The stack of past papers were on the desk.
E. Nomsa was tired. She kept working.
F. the tutor said the exam does not care how tired you are
G. The city opens up ahead, orange under the streetlights.
H. \"You are between jobs,\" the manager said gently.
I. The tutor spoke ____ (calm) to the class.
J. The nurse said that she was tired.
K. Text message: \"hey gals dnt 4get 2 bring ur past pprs 2moro k? thx\"
L. She told her mother that she was tired.''';