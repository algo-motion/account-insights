// .apex ファイルには匿名 Apex を保存する。
// VS Code で Apex のテキストを選択して次のコマンドを実行すると、匿名 Apex を実行できる:
//     SFDX: Execute Anonymous Apex with Currently Selected Text
// 次のコマンドでファイル全体を実行することもできる:
//     SFDX: Execute Anonymous Apex with Editor Contents

string tempvar = 'ここに名前を入力';
System.debug('こんにちは、世界！');
System.debug('私の名前は ' + tempvar);