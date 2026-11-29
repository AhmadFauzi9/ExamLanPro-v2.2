<?php
require __DIR__ . '/../backend/helpers/Utils.php';
require __DIR__ . '/../backend/services/ScoringEngine.php';

$quiz = ['questions' => [
    ['type' => 'mc', 'question' => 'A', 'options' => ['a', 'b'], 'answer' => 0],
    ['type' => 'scaled', 'question' => 'B', 'options' => [['text' => 'x', 'score' => 0], ['text' => 'y', 'score' => 4]]]
]];
foreach ([
    [[0, 1], [0, 1], 100],
    [[0, 1], [1, 1], 50],
    [[0, 1], [0, 0], 50],
    [[0], [0], 100]
] as [$order, $answers, $expected]) {
    [$score] = ScoringEngine::calculateSubmission($quiz, $order, $answers);
    if ($score !== $expected) {
        fwrite(STDERR, "Nilai $score tidak sesuai $expected\n");
        exit(1);
    }
}
echo "Pengujian nilai paket campuran lulus.\n";
$matching = ['id' => 'q', 'questions' => [['type'=>'matching', 'question'=>'Jodohkan', 'premises'=>['a','b'], 'targets'=>['x','y'], 'pairs'=>[1,0]]]];
$public = ScoringEngine::publicAttemptQuiz($matching, ['question_order'=>[0]]);
if (array_key_exists('pairs', $public['questions'][0])) { throw new RuntimeException('Kunci menjodohkan bocor.'); }
$scaled = ['questions'=>[['type'=>'scaled','question'=>'Skala','options'=>[['text'=>'Ya','score'=>4],['text'=>'Tidak','score'=>0]]]]];
[$score,$correct,$wrong] = ScoringEngine::calculateSubmission($scaled,[0],[]);
if ($score !== 0 || $correct !== 0 || $wrong !== 1) { throw new RuntimeException('Soal skala kosong memperoleh poin.'); }
echo "Lulus: kunci menjodohkan tersembunyi dan soal skala kosong tidak diberi poin.\n";
