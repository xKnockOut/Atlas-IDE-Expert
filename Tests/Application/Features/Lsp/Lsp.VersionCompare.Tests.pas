unit Lsp.VersionCompare.Tests;

// Tests für den Befehl atlas.server.compareForms (#2583): zwei Fassungen als Base64, Zeilen mit Art, Werten und
// Kennzeichen, binäre Formulare, fehlende Fassung, ungültige Argumente.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspVersionCompareTests = class
  public
    [Test]
    procedure ReportsChangedProperty;
    [Test]
    procedure MarksPositionsAndEvents;
    [Test]
    procedure ReportsDataSizes;
    [Test]
    procedure ReadsBinaryForm;
    [Test]
    procedure MissingOldVersionReportsNewComponents;
    [Test]
    procedure IdenticalVersionsHaveNoChanges;
    [Test]
    procedure UnreadableVersionIsNamedInsteadOfCompared;
    [Test]
    procedure RefusesMissingAndBrokenArguments;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.NetEncoding,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Lsp.VersionCompare;

const
  cForm = 'object Form1: TForm1'#13#10 +
    '  Caption = ''Kunden'''#13#10 +
    '  object Button1: TButton'#13#10 +
    '    Left = 8'#13#10 +
    '    Caption = ''OK'''#13#10 +
    '    OnClick = Button1Click'#13#10 +
    '  end'#13#10 +
    'end'#13#10;

function Encoded(const AText: string): string;
begin
  Result := StringReplace(TNetEncoding.Base64.EncodeBytesToString(TEncoding.UTF8.GetBytes(AText)), #13#10, '',
    [rfReplaceAll]);
end;

/// <summary>Antwort des Befehls auf AArguments; der Aufrufer gibt sie frei.</summary>
function Ask(const AArguments: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := TJsonRead.ParseArray(AArguments);
  try
    Result := TLspVersionCompare.Forms(mArguments) as TJSONObject;
  finally
    mArguments.Free;
  end;
end;

/// <summary>Antwort zu zwei Fassungen als kompakter Text.</summary>
function Compared(const AOld, ANew: string): string;
begin
  Result := TJsonBuild.TextAndFree(Ask('[{"old":"' + AOld + '","new":"' + ANew + '"}]'));
end;

/// <summary>Fehlercode, den Ask wirft; 0 ohne Fehler.</summary>
function CodeOfAsk(const AArguments: string): Integer;
begin
  Result := 0;
  try
    Ask(AArguments).Free;
  except
    on E: EJsonRpcError do
    begin
      Result := E.Code;
    end;
  end;
end;

{ TLspVersionCompareTests }

procedure TLspVersionCompareTests.ReportsChangedProperty;
begin
  Assert.AreEqual('{"changes":[{"kind":"propertyChanged","component":"Button1","type":"TButton","object":"object",' +
    '"parent":"Form1","property":"Caption","old":"''OK''","new":"''Ja''"}]}',
    Compared(Encoded(cForm), Encoded(StringReplace(cForm, '''OK''', '''Ja''', []))));
end;

procedure TLspVersionCompareTests.MarksPositionsAndEvents;
var
  mNew, mAnswer: string;
begin
  mNew := StringReplace(StringReplace(cForm, 'Left = 8', 'Left = 16', []), 'OnClick = Button1Click',
    'OnClick = OkClick', []);
  mAnswer := Compared(Encoded(cForm), Encoded(mNew));
  Assert.Contains(mAnswer, '"property":"Left","old":"8","new":"16","position":true');
  Assert.Contains(mAnswer, '"property":"OnClick","old":"Button1Click","new":"OkClick","event":true');
end;

procedure TLspVersionCompareTests.ReportsDataSizes;
const
  cOld = 'object Form1: TForm1'#13#10 +
    '  Icon.Data = {'#13#10 + '    0001020304}'#13#10 +
    'end'#13#10;
var
  mAnswer: string;
begin
  mAnswer := Compared(Encoded(cOld), Encoded(StringReplace(cOld, '0001020304', '000102', [])));
  Assert.Contains(mAnswer, '"data":true,"oldSize":5,"newSize":3');
end;

procedure TLspVersionCompareTests.ReadsBinaryForm;
var
  mBinary: TBytes;
  mOld, mAnswer: string;
begin
  // TPF0, Klasse, Name, Eigenschaft Caption (Kurztext), Ende der Eigenschaften und Kinder.
  mBinary := TEncoding.ASCII.GetBytes('TPF0'#6'TForm1'#5'Form1'#7'Caption'#6#3'Alt'#0#0);
  mOld := StringReplace(TNetEncoding.Base64.EncodeBytesToString(mBinary), #13#10, '', [rfReplaceAll]);
  mAnswer := Compared(mOld, Encoded('object Form1: TForm1'#13#10'  Caption = ''Neu'''#13#10'end'#13#10));
  Assert.Contains(mAnswer, '"property":"Caption","old":"''Alt''","new":"''Neu''"');
end;

procedure TLspVersionCompareTests.MissingOldVersionReportsNewComponents;
var
  mAnswer: string;
begin
  mAnswer := Compared('', Encoded(cForm));
  Assert.Contains(mAnswer, '"kind":"added","component":"Button1","type":"TButton"');
end;

procedure TLspVersionCompareTests.IdenticalVersionsHaveNoChanges;
begin
  Assert.AreEqual('{"changes":[]}', Compared(Encoded(cForm), Encoded(cForm)));
end;

procedure TLspVersionCompareTests.UnreadableVersionIsNamedInsteadOfCompared;
const
  cUnreadable = '{"changes":[],"unreadable":true}';
  cPointer = 'version https://git-lfs.github.com/spec/v1'#10'size 4711'#10;
begin
  // Sonst hieße es „alles neu“, „alles entfernt“ oder „keine Änderungen“, obwohl nichts verglichen wurde.
  Assert.AreEqual(cUnreadable, Compared(Encoded(cPointer), Encoded(cForm)), 'alter Stand');
  Assert.AreEqual(cUnreadable, Compared(Encoded(cForm), Encoded(cPointer)), 'neuer Stand');
  Assert.AreEqual(cUnreadable, Compared(Encoded(cPointer), Encoded(cPointer + 'x')), 'beide');
  Assert.AreEqual(cUnreadable, Compared(Encoded(cForm), Encoded('object Form1: TForm1'#13#10'  Caption ='#13#10)),
    'abgeschnitten');
end;

procedure TLspVersionCompareTests.RefusesMissingAndBrokenArguments;
begin
  Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, CodeOfAsk('[]'));
  Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, CodeOfAsk('[{"file":"a.dfm"}]'));
  Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, CodeOfAsk('[{"old":"","new":"%%%"}]'));
end;

end.
