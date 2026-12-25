const check=require('../web/grammar.js')
const assert=require('node:assert/strict')
const cases=[
 ['He go to school every day.','He goes to school every day.'],
 ["She don't likes coffee.","She doesn't like coffee."],
 ["I didn't went there.","I didn't go there."],
 ['Does she speaks English?','Does she speak English?'],
 ['Did he ate dinner?','Did he eat dinner?'],
 ['I am agree with you.','I agree with you.'],
 ['Yesterday I go home.','Yesterday I went home.'],
 ['I have went there.','I have gone there.'],
 ['He have seen it.','He has seen it.'],
 ['She has ate dinner.','She has eaten dinner.'],
 ['We was hungry.','We were hungry.'],
 ['You is late.','You are late.'],
 ['They likes apples.','They like apples.'],
 ['He can plays tennis.','He can play tennis.'],
 ['She should to go.','She should go.'],
 ['They are play football.','They are playing football.'],
 ['I going home.','I am going home.'],
 ['There is many people.','There are many people.'],
 ['I want learn English.','I want to learn English.'],
 ['She enjoys to swim.','She enjoys swimming.'],
 ['I need a umbrella.','I need an umbrella.'],
 ['He is a honest person.','He is an honest person.'],
 ['It is an university.','It is a university.'],
 ['She is interested on music.','She is interested in music.'],
 ['I listen music.','I listen to music.'],
 ['He went to home.','He went home.'],
 ['We discussed about it.','We discussed it.'],
 ['I have two childs.','I have two children.'],
 ['She have 20 years old.','She is 20 years old.'],
 ['I buyed a book.','I bought a book.'],
 ['I very like it.','I really like it.'],
 ['She happy.','She is happy.'],
 ['He go home.\nThey is hungry.','He goes home.\nThey are hungry.'],
 ['She doesn’t likes it.',"She doesn't like it."]
]
const clean=[
 'He works here.','I have a car.','She has been to London.','They went home yesterday.',
 'We were happy.','Does she like apples?','Why did he leave?','Do you like music?',
 'Can she speak English?', 'How are you doing?', 'I would like to go home.',
 'If I were you, I would stay.', 'I suggest that he go.', 'She can swim.',
 'We have a meeting tomorrow.', 'It is an hour away.', 'It is a useful tool.',
 'I have a university degree.', 'She is an engineer.', 'I want to learn English.',
 'I am going to school.', 'I have seen it.', 'They play football every day.',
 'I read a book yesterday.', 'He did not go home.', 'He is like his brother.',
 'Can you tell me what she does?', 'I have been here since yesterday.', 'I have work to do.',
 'This is my book.', 'I have two children.', 'Tehran is the capital of Iran.'
]
for(const [source,expected] of cases){
 const {changes,corrected}=check(source)
 assert.equal(corrected,expected,source)
 assert.ok(changes.length&&changes.every(c=>c.before!==c.after&&/[آ-ی]/.test(c.reason)),source)
 assert.equal(check(expected).changes.length,0,expected)
}
for(const source of clean)assert.deepEqual(check(source),{corrected:source,changes:[]},source)
console.log(cases.length+' corrections and '+clean.length+' unchanged examples passed')
