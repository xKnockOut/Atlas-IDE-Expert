unit Lsp.Adapters.VersionCompare.Tests;

// Tests für die Vergleichsbefehle: atlas.server.compareForms (#2583) mit Art, Werten und Kennzeichen, binären
// Formularen und fehlender Fassung; atlas.server.compareUnits (#3954) mit Zeilen je Teil, Umbenennen, Verschieben in
// eine andere Unit und nicht parsbarem Stand; ungültige Argumente beider Befehle.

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
    [Test]
    procedure UnitsReportChangedPartWithLines;
    [Test]
    procedure UnitsReportAddedAndRemovedParts;
    [Test]
    procedure UnitsReportIdentifierRename;
    [Test]
    procedure UnitsReportMoveToUnitOfTheCommit;
    [Test]
    procedure UnitsThatDoNotParseSaySo;
    [Test]
    procedure UnitsAnswerAllEntriesAsTree;
    [Test]
    procedure UnitsRefuseBrokenArguments;
    /// <summary>Eine geänderte uses-Klausel, ein Kopfkommentar und ein Programm stehen in der Antwort.</summary>
    [Test]
    procedure UnitsReportEverythingElse;
    /// <summary>Andere Sichtbarkeit und zugleich geändert und verschoben.</summary>
    [Test]
    procedure UnitsReportPlaceAndMove;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.NetEncoding,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Adapters.VersionCompare;

const
  cForm = 'object Form1: TForm1'#13#10 +
    '  Caption = ''Kunden'''#13#10 +
    '  object Button1: TButton'#13#10 +
    '    Left = 8'#13#10 +
    '    Caption = ''OK'''#13#10 +
    '    OnClick = Button1Click'#13#10 +
    '  end'#13#10 +
    'end'#13#10;

  cUnit = 'unit Kasse.Main;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TKasse = class'#13#10 +
    '    FTimeout: Integer;'#13#10 +
    '    procedure Buchen;'#13#10 +
    '    procedure Drucken;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TKasse.Buchen;'#13#10 +
    'begin'#13#10 +
    '  FTimeout := 1;'#13#10 +
    'end;'#13#10 +
    'procedure TKasse.Drucken;'#13#10 +
    'begin'#13#10 +
    '  WriteLn(FTimeout);'#13#10 +
    'end;'#13#10 +
    'end.'#13#10;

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

/// <summary>Antwort von compareUnits zu zwei Fassungen und den Units des Commits AUnits (JSON-Liste).</summary>
function ComparedUnits(const AOld, ANew, AUnits: string): string;
var
  mArguments: TJSONArray;
begin
  mArguments := TJsonRead.ParseArray('[{"old":"' + Encoded(AOld) + '","new":"' + Encoded(ANew) + '","units":' +
    AUnits + '}]');
  try
    Result := TJsonBuild.TextAndFree(TLspVersionCompare.Units(mArguments));
  finally
    mArguments.Free;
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

procedure TLspVersionCompareTests.UnitsReportChangedPartWithLines;
begin
  Assert.AreEqual('{"parsed":true,"unchanged":4,"changes":[{"kind":"changed","name":"TKasse.Buchen","added":2,' +
    '"removed":1,"oldFrom":10,"oldTo":13,"old":[6,6,10,13],"newFrom":10,"newTo":14,"new":[6,6,10,14]}]}',
    ComparedUnits(cUnit, StringReplace(cUnit, 'FTimeout := 1;', 'FTimeout := 2;'#13#10'  Drucken;', []), '[]'));
end;

procedure TLspVersionCompareTests.UnitsReportAddedAndRemovedParts;
var
  mAnswer: string;
begin
  mAnswer := ComparedUnits(cUnit, StringReplace(cUnit, 'end.', 'procedure Neu;'#13#10'begin'#13#10'end;'#13#10'end.', []),
    '[]');
  Assert.Contains(mAnswer, '{"kind":"added","name":"Neu","added":3,"newFrom":18,"newTo":20,"new":[18,20]}');
  mAnswer := ComparedUnits(StringReplace(cUnit, 'end.', 'procedure Alt;'#13#10'begin'#13#10'end;'#13#10'end.', []), cUnit,
    '[]');
  Assert.Contains(mAnswer, '{"kind":"removed","name":"Alt","removed":3,"oldFrom":18,"oldTo":20,"old":[18,20]}');
end;

procedure TLspVersionCompareTests.UnitsReportIdentifierRename;
begin
  Assert.Contains(ComparedUnits(cUnit, StringReplace(cUnit, 'FTimeout', 'FTimeoutMs', [rfReplaceAll]), '[]'),
    '{"kind":"identifierRenamed","name":"FTimeout","oldName":"FTimeout","newName":"FTimeoutMs","places":3}');
end;

procedure TLspVersionCompareTests.UnitsReportMoveToUnitOfTheCommit;
const
  cRoutine = 'procedure Rechnen;'#13#10'begin'#13#10'  WriteLn(1);'#13#10'  WriteLn(2);'#13#10'end;'#13#10'end.';
var
  mTarget, mAnswer: string;
begin
  mTarget := StringReplace(StringReplace(cUnit, 'Kasse.Main', 'Kasse.Bon', []), 'end.', cRoutine, []);
  mAnswer := ComparedUnits(StringReplace(cUnit, 'end.', cRoutine, []), cUnit,
    '[{"file":"Kasse.Bon.pas","old":"","new":"' + Encoded(mTarget) + '"}]');
  Assert.Contains(mAnswer, '"kind":"movedToUnit","name":"Rechnen"');
  Assert.Contains(mAnswer, '"targetUnit":"Kasse.Bon.pas","targetName":"Rechnen","targetLine":18');
  Assert.DoesNotContain(mAnswer, 'bodyChanged');
end;

procedure TLspVersionCompareTests.UnitsThatDoNotParseSaySo;
begin
  Assert.AreEqual('{"parsed":false,"unchanged":0,"changes":[]}', ComparedUnits(cUnit, 'unit ; interface (', '[]'));
end;

procedure TLspVersionCompareTests.UnitsAnswerAllEntriesAsTree;
var
  mArguments: TJSONArray;
  mAnswer: string;
begin
  mArguments := TJsonRead.ParseArray('[{"old":"' + Encoded(cUnit) + '","new":"' +
    Encoded(StringReplace(cUnit, 'FTimeout := 1;', 'FTimeout := 2;', [])) + '","tree":true}]');
  try
    mAnswer := TJsonBuild.TextAndFree(TLspVersionCompare.Units(mArguments));
  finally
    mArguments.Free;
  end;
  Assert.StartsWith('{"tree":{"parsed":true,"entries":[', mAnswer);
  Assert.Contains(mAnswer, '"state":"changed","kind":"routine","owner":"TKasse","name":"Buchen"');
  Assert.Contains(mAnswer, '"state":"same"', 'auch gleiche Einträge');
  Assert.DoesNotContain(mAnswer, '"changes"');
end;

procedure TLspVersionCompareTests.UnitsRefuseBrokenArguments;
var
  mArguments: TJSONArray;
begin
  mArguments := TJsonRead.ParseArray('[{"old":"","new":"","units":[{"file":"a.pas","old":""}]}]');
  try
    Assert.WillRaise(
      procedure
      begin
        TLspVersionCompare.Units(mArguments).Free;
      end, EJsonRpcError);
  finally
    mArguments.Free;
  end;
end;

procedure TLspVersionCompareTests.UnitsReportEverythingElse;
var
  mAnswer: string;
begin
  mAnswer := ComparedUnits(cUnit, '// Kopf'#13#10 + StringReplace(cUnit, 'implementation',
    'implementation'#13#10'uses Bon;', []), '[]');
  Assert.Contains(mAnswer, '{"kind":"added","name":"uses Bon","added":1,"newFrom":11,"newTo":11,"new":[11,11]}');
  Assert.Contains(mAnswer, '{"kind":"changed","name":"\u00DCbriges (Direktiven, lose Kommentare)","added":1,');
  mAnswer := ComparedUnits('program P;'#13#10'begin'#13#10'end.', 'program P;'#13#10'begin'#13#10'  Run;'#13#10'end.',
    '[]');
  Assert.Contains(mAnswer, '{"kind":"changed","name":"begin","added":1,');
end;

procedure TLspVersionCompareTests.UnitsReportPlaceAndMove;
var
  mNew: string;
begin
  mNew := StringReplace(cUnit, '    procedure Drucken;', '  protected'#13#10'    procedure Drucken;', []);
  Assert.Contains(ComparedUnits(StringReplace(cUnit, '    procedure Drucken;',
    '  private'#13#10'    procedure Drucken;', []), mNew, '[]'),
    '{"kind":"changed","name":"TKasse.Drucken","place":"protected","oldPlace":"private",');
  mNew := StringReplace(cUnit, 'implementation', 'implementation'#13#10'procedure Eins;'#13#10'begin'#13#10'end;', []);
  Assert.Contains(ComparedUnits(mNew, StringReplace(cUnit, 'end.', 'procedure Eins;'#13#10'begin'#13#10'  Zwei;'#13#10 +
    'end;'#13#10'end.', []), '[]'), '{"kind":"changed","name":"Eins","added":1,"relocated":true,');
end;

end.
