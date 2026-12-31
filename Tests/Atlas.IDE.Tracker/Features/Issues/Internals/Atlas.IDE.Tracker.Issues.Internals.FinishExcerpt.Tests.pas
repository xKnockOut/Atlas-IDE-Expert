/// <summary>Tests zum Auszug der Änderungen für die KI-Einschätzung beim Beenden (#2053): Methoden, Zeilen, Kürzen und
/// das Wiederfinden einer genannten Stelle.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.FinishExcerpt.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Tracker.Issues.Internals.FinishExcerpt;

type
  /// <summary>Eine geänderte Datei mit ihrem Text.</summary>
  TFinishSource = record
    /// <summary>Voller Pfad und geänderte Zeilen.</summary>
    Change: TAtlasChangedFile;
    /// <summary>Text der Datei.</summary>
    Text: string;
  end;

  /// <summary>Tests von TAtlasFinishExcerpts und TAtlasFinishExcerpt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasFinishExcerptTests = class
  private
    /// <summary>Unit mit den Methoden TLaden.Oeffnen (Zeilen 13 bis 17) und TLaden.Schliessen (19 bis 22).</summary>
    class function ShopText: string; static;
    /// <summary>Quelle AFileName mit AText und den geänderten Zeilen AFirst bis ALast (ab 1); 0 = ganz neu.</summary>
    class function SourceOf(const AFileName, AText: string; AFirst, ALast: Integer): TFinishSource; static;
    /// <summary>Ganz neue Datei AFileName mit ACount Zeilen „Wert := N;“.</summary>
    class function LongSource(const AFileName: string; ACount: Integer): TFinishSource; static;
    /// <summary>Auszug aus ASources in der Arbeitskopie ARoot mit höchstens AMaxChars Zeichen.</summary>
    class function Build(const ARoot: string; const ASources: TArray<TFinishSource>; AMaxChars: Integer):
      TAtlasFinishExcerpt; static;
  public
    /// <summary>Je Datei die geänderten Methoden, danach die geänderten Zeilen mit Methode und Nummer.</summary>
    [Test]
    procedure NamesMethodsAndLines;
    /// <summary>Zeilen außerhalb jeder Methode stehen unter „declarations“.</summary>
    [Test]
    procedure LinesOutsideMethodsAreDeclarations;
    /// <summary>Leerzeilen, begin, end und uses-Einträge fallen weg; die Methode bleibt genannt.</summary>
    [Test]
    procedure DropsLinesWithoutContent;
    /// <summary>Ein Aufruf ohne Argumente ist kein Eintrag in uses.</summary>
    [Test]
    procedure KeepsCallsWithoutArguments;
    /// <summary>In einer Projektdatei fallen auch die Einträge mit Pfad weg.</summary>
    [Test]
    procedure DropsUnitsOfAProgram;
    /// <summary>Lange Zeilen sind gekürzt.</summary>
    [Test]
    procedure ShortensLongLines;
    /// <summary>Der Auszug hält die Grenze ein; kleine Dateien stehen ganz da, große sind gekürzt.</summary>
    [Test]
    procedure KeepsTheLimit;
    /// <summary>Mit sehr vielen Dateien hält der Auszug die Grenze ein, und jede Datei darin zeigt etwas.</summary>
    [Test]
    procedure KeepsTheLimitWithManyFiles;
    /// <summary>Kleine Teile bekommen, was sie brauchen, den Rest teilen sich die großen.</summary>
    [Test]
    procedure SharesTheRest;
    /// <summary>Eine genannte Stelle gilt nur, wenn Datei und Zeile im Auszug stehen.</summary>
    [Test]
    procedure LocatesOnlyWhatWasSent;
    /// <summary>Leer ist der Auszug, solange keine Datei eine Zeile beiträgt.</summary>
    [Test]
    procedure EmptyWithoutLines;
    /// <summary>uses-Abschnitte fallen ganz weg, auch mit mehreren Units je Zeile; Werte einer Aufzählung nicht.
    /// </summary>
    [Test]
    procedure DropsWholeUsesClauses;
    /// <summary>„uses“ am Zeilenanfang eines Kommentars in einer Methode lässt keine Zeilen dahinter fallen.</summary>
    [Test]
    procedure UsesInAMethodIsJustAWord;
    /// <summary>Zeilennummern wie bei Git: Ein einzelnes #13 zählt nicht.</summary>
    [Test]
    procedure CountsLinesLikeGit;
    /// <summary>Zeilen einer geschachtelten Routine stehen unter ihrer Methode.</summary>
    [Test]
    procedure NestedRoutineBelongsToItsMethod;
    /// <summary>Pfad unter der Wurzel, unabhängig von Schrägstrich und Schreibweise.</summary>
    [Test]
    procedure TellsPathsInsideTheRoot;
    /// <summary>Der bloße Dateiname genügt, solange er eindeutig ist.</summary>
    [Test]
    procedure LocatesByUniqueFileName;
    /// <summary>Außerhalb der Arbeitskopie steht nur der Dateiname, nie der Pfad.</summary>
    [Test]
    procedure HidesPathsOutsideTheRoot;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Wurzel der Arbeitskopie.</summary>
  cRoot = 'C:\Src';
  /// <summary>Grenze, die keine Datei erreicht.</summary>
  cPlenty = 48000;

{ TAtlasFinishExcerptTests }

class function TAtlasFinishExcerptTests.ShopText: string;
begin
  Result := string.Join(#13#10, TArray<string>.Create('unit Laden;', 'interface', 'uses', '  System.SysUtils,',
    '  Kasse;', 'type', '  TLaden = class', '    procedure Oeffnen;', '    procedure Schliessen;', '  end;',
    'implementation', '', 'procedure TLaden.Oeffnen;', 'begin', '  Kasse.Einschalten;', '  Licht(True);', 'end;', '',
    'procedure TLaden.Schliessen;', 'begin', '  Licht(False);', 'end;', '', 'end.'));
end;

class function TAtlasFinishExcerptTests.SourceOf(const AFileName, AText: string; AFirst, ALast: Integer):
  TFinishSource;
begin
  Result := Default(TFinishSource);
  Result.Change.FileName := AFileName;
  Result.Text := AText;
  Result.Change.Whole := AFirst = 0;
  if AFirst > 0 then
  begin
    SetLength(Result.Change.Spans, 1);
    Result.Change.Spans[0].First := AFirst - 1;
    Result.Change.Spans[0].Last := ALast - 1;
  end;
end;

class function TAtlasFinishExcerptTests.LongSource(const AFileName: string; ACount: Integer): TFinishSource;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := nil;
  SetLength(mLines, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    mLines[mIndex] := Format('Wert := %d;', [mIndex + 1]);
  end;
  Result := SourceOf(AFileName, string.Join(#10, mLines), 0, 0);
end;

class function TAtlasFinishExcerptTests.Build(const ARoot: string; const ASources: TArray<TFinishSource>;
  AMaxChars: Integer): TAtlasFinishExcerpt;
var
  mExcerpts: TAtlasFinishExcerpts;
  mSource: TFinishSource;
begin
  mExcerpts := TAtlasFinishExcerpts.Create(ARoot);
  try
    for mSource in ASources do
    begin
      mExcerpts.Add(mSource.Change, mSource.Text);
    end;
    Result := mExcerpts.Build(AMaxChars);
  finally
    mExcerpts.Free;
  end;
end;

procedure TAtlasFinishExcerptTests.NamesMethodsAndLines;
var
  mText: string;
begin
  mText := Build(cRoot, [SourceOf('C:\Src\Shop\Laden.pas', ShopText, 16, 21)], cPlenty).Text;
  Assert.AreEqual(string.Join(#10, TArray<string>.Create(
    'Changed files with the methods that contain changes:',
    '- Shop/Laden.pas: TLaden.Oeffnen, TLaden.Schliessen',
    '',
    'New and changed lines (shortened, with line numbers):',
    '== Shop/Laden.pas',
    '[TLaden.Oeffnen]',
    '16: Licht(True);',
    '[TLaden.Schliessen]',
    '19: procedure TLaden.Schliessen;',
    '21: Licht(False);', '')), mText);
end;

procedure TAtlasFinishExcerptTests.LinesOutsideMethodsAreDeclarations;
var
  mText: string;
begin
  mText := Build(cRoot, [SourceOf('C:\Src\Laden.pas', ShopText, 7, 8)], cPlenty).Text;
  Assert.IsTrue(mText.Contains('- Laden.pas'#10), mText);
  Assert.IsTrue(mText.Contains('== Laden.pas'#10'[declarations]'#10'7: TLaden = class'#10'8: procedure Oeffnen;'#10),
    mText);
end;

procedure TAtlasFinishExcerptTests.DropsLinesWithoutContent;
var
  mText: string;
begin
  mText := Build(cRoot, [SourceOf('C:\Src\Laden.pas', ShopText, 3, 5),
    SourceOf('C:\Src\Laden2.pas', ShopText, 17, 18)], cPlenty).Text;
  Assert.IsFalse(mText.Contains('System.SysUtils'), mText);
  Assert.IsFalse(mText.Contains('4:'), mText);
  Assert.IsTrue(mText.Contains('- Laden2.pas: TLaden.Oeffnen'#10), mText);
  Assert.IsFalse(mText.Contains('17:'), mText);
  Assert.IsFalse(mText.Contains('18:'), mText);
end;

procedure TAtlasFinishExcerptTests.KeepsCallsWithoutArguments;
var
  mText: string;
begin
  mText := Build(cRoot, [SourceOf('C:\Src\Laden.pas', ShopText, 14, 15)], cPlenty).Text;
  Assert.IsTrue(mText.EndsWith('[TLaden.Oeffnen]'#10'15: Kasse.Einschalten;'#10), mText);
end;

procedure TAtlasFinishExcerptTests.DropsUnitsOfAProgram;
var
  mText: string;
begin
  mText := Build(cRoot, [SourceOf('C:\Src\App.dpr', 'program App;'#10'uses'#10 +
    '  Laden in ''Laden.pas'','#10'  Haupt in ''Haupt.pas'' {Form1};'#10'begin'#10'  Starten(1);'#10'end.', 0, 0)],
    cPlenty).Text;
  Assert.IsFalse(mText.Contains('Laden.pas'), mText);
  Assert.IsFalse(mText.Contains('Haupt.pas'), mText);
  Assert.IsTrue(mText.Contains('6: Starten(1);'), mText);
end;

procedure TAtlasFinishExcerptTests.ShortensLongLines;
var
  mText: string;
begin
  mText := Build(cRoot, [SourceOf('C:\Src\A.pas', '  ' + StringOfChar('x', 500) + ' := 1;', 0, 0)],
    cPlenty).Text;
  Assert.IsTrue(mText.Contains('1: ' + StringOfChar('x', TAtlasFinishExcerpts.cMaxLine - 1) + '…'#10), mText);
end;

procedure TAtlasFinishExcerptTests.KeepsTheLimit;
var
  mText: string;
begin
  mText := Build(cRoot, [LongSource('C:\Src\Gross.pas', 2000), LongSource('C:\Src\Klein.pas', 3),
    LongSource('C:\Src\Riesig.pas', 5000)], 4000).Text;
  Assert.IsTrue(Length(mText) <= 4000, Length(mText).ToString);
  Assert.IsTrue(Length(mText) > 3800, 'Platz genutzt: ' + Length(mText).ToString);
  Assert.IsTrue(mText.Contains('== Klein.pas'#10'[declarations]'#10'1: Wert := 1;'#10'2: Wert := 2;'#10 +
    '3: Wert := 3;'#10'== Riesig.pas'), mText);
  Assert.IsTrue(mText.EndsWith(#10'…'#10), mText);
end;

procedure TAtlasFinishExcerptTests.KeepsTheLimitWithManyFiles;
var
  mSources: TArray<TFinishSource>;
  mIndex: Integer;
  mExcerpt: TAtlasFinishExcerpt;
  mFile: TAtlasFinishExcerptFile;
begin
  mSources := nil;
  SetLength(mSources, 1500);
  for mIndex := 0 to High(mSources) do
  begin
    mSources[mIndex] := LongSource(Format('C:\Src\Packages\Laden\Source\Verkauf\Laden.Verkauf.Unit%d.pas', [mIndex]),
      50);
  end;
  mExcerpt := Build(cRoot, mSources, 20000);
  Assert.IsTrue(Length(mExcerpt.Text) <= 20000, Length(mExcerpt.Text).ToString);
  Assert.IsTrue(Length(mExcerpt.Text) > 15000, 'Platz genutzt: ' + Length(mExcerpt.Text).ToString);
  Assert.IsTrue(Length(mExcerpt.Files) >= 30, Length(mExcerpt.Files).ToString);
  for mFile in mExcerpt.Files do
  begin
    Assert.IsTrue(Length(mFile.Lines) >= 10, mFile.Name + ' zeigt etwas');
  end;
end;

procedure TAtlasFinishExcerptTests.SharesTheRest;
var
  mShares: TArray<Integer>;
begin
  mShares := TAtlasFinishExcerpts.Shares([500, 10, 40, 900], 250);
  Assert.AreEqual(Integer(100), mShares[0]);
  Assert.AreEqual(Integer(10), mShares[1]);
  Assert.AreEqual(Integer(40), mShares[2]);
  Assert.AreEqual(Integer(100), mShares[3]);
  mShares := TAtlasFinishExcerpts.Shares([5, 7], 250);
  Assert.AreEqual(Integer(5), mShares[0]);
  Assert.AreEqual(Integer(7), mShares[1]);
  Assert.AreEqual(Integer(0), TAtlasFinishExcerpts.Shares([5], -3)[0], 'kein Platz');
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasFinishExcerpts.Shares(nil, 10))));
end;

procedure TAtlasFinishExcerptTests.LocatesOnlyWhatWasSent;
var
  mExcerpt: TAtlasFinishExcerpt;
  mFileName: string;
begin
  mExcerpt := Build(cRoot, [SourceOf('C:\Src\Shop\Laden.pas', ShopText, 15, 17)], cPlenty);
  Assert.IsTrue(mExcerpt.Locate('Shop/Laden.pas', 16, mFileName));
  Assert.AreEqual('C:\Src\Shop\Laden.pas', mFileName);
  Assert.IsTrue(mExcerpt.Locate('shop\laden.PAS', 15, mFileName), 'Schreibweise zählt nicht');
  Assert.IsFalse(mExcerpt.Locate('Shop/Laden.pas', 17, mFileName), 'end; stand nicht im Auszug');
  Assert.AreEqual('', mFileName);
  Assert.IsFalse(mExcerpt.Locate('Shop/Laden.pas', 21, mFileName), 'nicht geändert');
  Assert.IsFalse(mExcerpt.Locate('Shop/Kasse.pas', 16, mFileName), 'erfundene Datei');
  Assert.IsFalse(mExcerpt.Locate('', 16, mFileName));
end;

procedure TAtlasFinishExcerptTests.EmptyWithoutLines;
var
  mFiles: TArray<TAtlasFinishExcerptFile>;
begin
  Assert.IsTrue(Build(cRoot, nil, cPlenty).Files = nil, 'keine Datei');
  Assert.IsTrue(Build(cRoot, [SourceOf('C:\Src\Laden.pas', '', 0, 0),
    SourceOf('C:\Src\Laden2.pas', ShopText, 17, 18)], cPlenty).Files = nil, 'nichts zu zeigen');
  mFiles := Build(cRoot, [SourceOf('C:\Src\Kasse.pas', '', 0, 0),
    SourceOf('C:\Src\Laden.pas', ShopText, 15, 17)], cPlenty).Files;
  Assert.AreEqual(Integer(1), Integer(Length(mFiles)));
  Assert.AreEqual('C:\Src\Laden.pas', mFiles[0].FileName);
end;

procedure TAtlasFinishExcerptTests.DropsWholeUsesClauses;
var
  mText: string;
begin
  mText := Build(cRoot, [SourceOf('C:\Src\Laden.pas', string.Join(#13#10, TArray<string>.Create('unit Laden;',
    'interface', 'uses System.SysUtils, Geheim;', 'type', '  TFarbe = (', '    Rot,', '    Blau);',
    'implementation', 'uses', '  Kasse, Geheim2,', '{$IFDEF X} Geheim3, {$ENDIF}', '  Geheim4;', 'var',
    '  usesCount: Integer;', 'end.')), 0, 0)], cPlenty).Text;
  Assert.IsFalse(mText.Contains('Geheim'), mText);
  Assert.IsFalse(mText.Contains('Kasse'), mText);
  Assert.IsTrue(mText.Contains('6: Rot,'#10'7: Blau);'), 'Werte einer Aufzählung bleiben: ' + mText);
  Assert.IsTrue(mText.Contains('14: usesCount: Integer;'), mText);
end;

procedure TAtlasFinishExcerptTests.UsesInAMethodIsJustAWord;
var
  mText: string;
begin
  mText := Build(cRoot, [SourceOf('C:\Src\Laden.pas', string.Join(#10, TArray<string>.Create('unit Laden;',
    'interface', 'implementation', 'procedure Oeffnen;', 'begin', '  {', '  uses Kasse und Licht', '  }',
    '  Licht(True);', 'end;', 'end.')), 5, 10)], cPlenty).Text;
  Assert.IsTrue(mText.Contains('9: Licht(True);'), mText);
end;

procedure TAtlasFinishExcerptTests.CountsLinesLikeGit;
var
  mExcerpt: TAtlasFinishExcerpt;
begin
  // Ein einzelnes #13 trennt für Git und den Editor keine Zeile.
  mExcerpt := Build(cRoot, [SourceOf('C:\Src\Laden.pas', 'Eins;'#13#13#10'Zwei;'#13'Halb;'#10'Drei;', 3, 3)],
    cPlenty);
  Assert.IsTrue(mExcerpt.Text.Contains('3: Drei;'), mExcerpt.Text);
  Assert.IsFalse(mExcerpt.Text.Contains('Halb'), mExcerpt.Text);
end;

procedure TAtlasFinishExcerptTests.NestedRoutineBelongsToItsMethod;
var
  mText: string;
begin
  mText := Build(cRoot, [SourceOf('C:\Src\Laden.pas', string.Join(#10, TArray<string>.Create('unit Laden;',
    'interface', 'implementation', 'procedure Aussen;', '  procedure Innen;', '  begin', '    Zaehle(1);', '  end;',
    'begin', '  Zaehle(2);', 'end;', 'end.')), 7, 10)], cPlenty).Text;
  Assert.IsTrue(mText.Contains('[Aussen]'#10'7: Zaehle(1);'#10'10: Zaehle(2);'), mText);
end;

procedure TAtlasFinishExcerptTests.TellsPathsInsideTheRoot;
var
  mName: string;
begin
  Assert.IsTrue(TAtlasFinishExcerpts.TryRelative('//server/Repo', '\\server\repo\Src\Laden.pas', mName));
  Assert.AreEqual('Src/Laden.pas', mName);
  Assert.IsFalse(TAtlasFinishExcerpts.TryRelative('C:\Repo', 'C:\Repo2\Laden.pas', mName), 'anderer Ordner');
  Assert.AreEqual('Laden.pas', mName);
  Assert.IsFalse(TAtlasFinishExcerpts.TryRelative('', 'C:\Repo\Laden.pas', mName), 'ohne Wurzel');
end;

procedure TAtlasFinishExcerptTests.LocatesByUniqueFileName;
var
  mExcerpt: TAtlasFinishExcerpt;
  mFileName: string;
begin
  mExcerpt := Build(cRoot, [LongSource('C:\Src\A\Laden.pas', 2),
    LongSource('C:\Src\B\Laden.pas', 2), LongSource('C:\Src\B\Kasse.pas', 2)], cPlenty);
  Assert.IsTrue(mExcerpt.Locate('Kasse.pas', 1, mFileName));
  Assert.AreEqual('C:\Src\B\Kasse.pas', mFileName);
  Assert.IsFalse(mExcerpt.Locate('Laden.pas', 1, mFileName), 'zweimal vorhanden');
  Assert.IsTrue(mExcerpt.Locate('B/Laden.pas', 1, mFileName));
  Assert.AreEqual('C:\Src\B\Laden.pas', mFileName);
end;

procedure TAtlasFinishExcerptTests.HidesPathsOutsideTheRoot;
var
  mText: string;
begin
  mText := Build('D:\Anders', [LongSource('C:\Users\Jemand\Laden.pas', 1)], cPlenty).Text;
  Assert.IsTrue(mText.Contains('== Laden.pas'#10), mText);
  Assert.IsFalse(mText.Contains('Jemand'), mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFinishExcerptTests);

end.
