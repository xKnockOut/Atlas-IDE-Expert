unit Atlas.IDE.Editor.Typing.Internals.PasteAs.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Einfügen als Delphi-Typen (#2558) im Editor: Argumente, Antwort, Einfügestelle.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasPasteAsTests = class
  public
    [Test]
    procedure HandlesPascalSources;
    [Test]
    procedure BuildsArguments;
    [Test]
    procedure ReadsAnswers;
    [Test]
    procedure RejectsInvalidAnswers;
    [Test]
    procedure InsertsAtLineStartWithLineBreakOfBuffer;
    [Test]
    procedure AppendsBehindTheEnd;
    [Test]
    procedure CountsLines;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Editor.Typing.Contract.PasteAs,
  Atlas.IDE.Editor.Typing.Internals.PasteAs;

/// <summary>Antwort aus dem JSON-Text AJson gelesen.</summary>
function Answer(const AJson: string): TAtlasPasteAsAnswer;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := TAtlasPasteAs.ReadAnswer(mValue);
  finally
    mValue.Free;
  end;
end;

{ TAtlasPasteAsTests }

procedure TAtlasPasteAsTests.HandlesPascalSources;
begin
  Assert.IsTrue(TAtlasPasteAs.Handles('C:\P\Unit1.pas'));
  Assert.IsTrue(TAtlasPasteAs.Handles('C:\P\Project.DPR'));
  Assert.IsTrue(TAtlasPasteAs.Handles('C:\P\Defs.inc'));
  Assert.IsFalse(TAtlasPasteAs.Handles('C:\P\Unit1.dfm'));
  Assert.IsFalse(TAtlasPasteAs.Handles('C:\P\data.json'));
end;

procedure TAtlasPasteAsTests.BuildsArguments;
var
  mRequest: TAtlasPasteAsRequest;
begin
  mRequest := Default(TAtlasPasteAsRequest);
  mRequest.Uri := 'file:///C:/P/U.pas';
  mRequest.Line := 4;
  mRequest.Text := '{"a": "x"}';
  mRequest.RootName := 'TOrder';
  mRequest.ObjectKind := 'class';
  mRequest.TabSize := 2;
  mRequest.InsertSpaces := True;
  Assert.AreEqual('["file:///C:/P/U.pas",4,"{\"a\": \"x\"}",{"rootName":"TOrder","objectKind":"class"},' +
    '{"tabSize":2,"insertSpaces":true}]', TAtlasPasteAs.Arguments(mRequest));
end;

procedure TAtlasPasteAsTests.ReadsAnswers;
var
  mAnswer: TAtlasPasteAsAnswer;
begin
  mAnswer := Answer('{"kind":"json","code":"type\n  TRoot = record\n  end;\n"}');
  Assert.AreEqual(Ord(TAtlasPasteAsKind.Json), Ord(mAnswer.Kind));
  Assert.AreEqual('type'#10'  TRoot = record'#10'  end;'#10, mAnswer.Code);
  mAnswer := Answer('{"kind":"table","code":"const\n"}');
  Assert.AreEqual(Ord(TAtlasPasteAsKind.Table), Ord(mAnswer.Kind));
  Assert.AreEqual(Ord(TAtlasPasteAsKind.None), Ord(Answer('{"kind":"none"}').Kind));
  Assert.AreEqual(Ord(TAtlasPasteAsKind.TooLarge), Ord(Answer('{"kind":"tooLarge"}').Kind));
end;

procedure TAtlasPasteAsTests.RejectsInvalidAnswers;
begin
  Assert.AreEqual(Ord(TAtlasPasteAsKind.Invalid), Ord(TAtlasPasteAs.ReadAnswer(nil).Kind));
  Assert.AreEqual(Ord(TAtlasPasteAsKind.Invalid), Ord(Answer('null').Kind));
  Assert.AreEqual(Ord(TAtlasPasteAsKind.Invalid), Ord(Answer('{"kind":"xml"}').Kind));
  // Erkannt, aber ohne Code.
  Assert.AreEqual(Ord(TAtlasPasteAsKind.Invalid), Ord(Answer('{"kind":"json"}').Kind));
end;

procedure TAtlasPasteAsTests.InsertsAtLineStartWithLineBreakOfBuffer;
begin
  Assert.AreEqual('a'#13#10'type'#13#10'  T = record'#13#10'  end;'#13#10'b'#13#10,
    TAtlasPasteAs.Inserted('a'#13#10'b'#13#10, 1, 'type'#10'  T = record'#10'  end;'#10));
  Assert.AreEqual('X'#10'a'#10, TAtlasPasteAs.Inserted('a'#10, 0, 'X'));
  Assert.AreEqual('a'#10'X'#10, TAtlasPasteAs.Inserted('a'#10, 1, 'X'#10));
end;

procedure TAtlasPasteAsTests.AppendsBehindTheEnd;
begin
  Assert.AreEqual('a'#10'X'#10, TAtlasPasteAs.Inserted('a', 3, 'X'#10));
  Assert.AreEqual('X'#10, TAtlasPasteAs.Inserted('', 0, 'X'#10));
end;

procedure TAtlasPasteAsTests.CountsLines;
begin
  Assert.AreEqual(0, TAtlasPasteAs.LineCount(''));
  Assert.AreEqual(3, TAtlasPasteAs.LineCount('a'#10'b'#10'c'#10));
  Assert.AreEqual(2, TAtlasPasteAs.LineCount('a'#13#10'b'));
end;

end.
