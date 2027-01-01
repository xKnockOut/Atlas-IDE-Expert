/// <summary>Tests von Core.BreakingChange.Reach: welche geänderten Dateien den Test erreichen.</summary>
/// <remarks>
/// Index aus drei kleinen Units: Der Test ruft TKasse.Buchen, dieses Runden; TLager nutzt niemand.</remarks>
unit Core.BreakingChange.Reach.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Core.BreakingChange.Blocks,
  Core.BreakingChange.Reach;

type
  /// <summary>Tests der Klasse TBreakingChangeReach.</summary>
  [TestFixture]
  TBreakingChangeReachTests = class
  private
    /// <summary>Symbolindex der drei Units.</summary>
    FIndex: ISymbolIndex;
    /// <summary>Namensauflösung über FIndex.</summary>
    FResolver: TNameResolver;
    /// <summary>Wie oft die Vorauswahl noch nach dem Abbruchwunsch fragen darf, bis er kommt; negativ = nie.</summary>
    FAsksLeft: Integer;
    /// <summary>Millisekunden, die jeder Blick auf die Uhr weiter ist.</summary>
    FTickMs: Int64;
    /// <summary>Quellen aus dem Index mit der Uhr FTickMs.</summary>
    function Sources: TBreakingChangeReachSources;
    /// <summary>Vorauswahl der Datei APath, in der sich die Zeile ALine (0-basiert) änderte; '' = scheidet aus.
    /// </summary>
    function Reached(const APath: string; ALine: Integer): string;
    /// <summary>Vorauswahl der Datei AFile mit dem Block ABlock.</summary>
    function Found(const AFile: TBreakingChangeFile; const ABlock: TBreakingChangeBlock): string;
  public
    /// <summary>Index aus den drei Units.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Index und Namensauflösung frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Änderung im Weg des Tests, auch über einen weiteren Aufruf, und im Test selbst.</summary>
    [Test]
    procedure KeepsFilesOnThePath;
    /// <summary>Eine Methode, die kein Test aufruft, scheidet aus.</summary>
    [Test]
    procedure DropsUnreachedFile;
    /// <summary>Ein geändertes Format betrifft jede Zeile, auch die auf dem Weg des Tests.</summary>
    [Test]
    procedure FormatConcernsWholeFile;
    /// <summary>Was die Analyse nicht verfolgen kann, bleibt: Daten, gelöschte Dateien, Dateien außerhalb der
    /// Projekte.</summary>
    [Test]
    procedure KeepsWhatCannotBeTraced;
    /// <summary>Ein Abbruchwunsch, auch erst mitten in der Analyse einer Datei, beendet die Vorauswahl.</summary>
    [Test]
    [TestCase('vorher', '0')]
    [TestCase('mittendrin', '1')]
    procedure CancelEndsPreselection(AAsks: Integer);
    /// <summary>Alle Dateien teilen sich ein Zeitlimit: Ist es verbraucht, bleiben die übrigen ungeprüft Kandidaten,
    /// auch die, die sonst ausschieden.</summary>
    [Test]
    procedure ExhaustedTimeKeepsRemainingFiles;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Semantics.References,
  Atlas.Common.Testing.AffectedTests.Types,
  Core.AffectedTests;

const
  /// <summary>Wurzel des Repositorys.</summary>
  cRoot = 'C:\P';
  /// <summary>Unit auf dem Weg des Tests.</summary>
  cCashPath = 'Source/Kasse.pas';
  /// <summary>Unit, die niemand nutzt.</summary>
  cStorePath = 'Source/Lager.pas';
  /// <summary>Unit des Tests.</summary>
  cTestPath = 'Tests/Kasse.Tests.pas';
  /// <summary>Der gesuchte Test.</summary>
  cTestName = 'Kasse.Tests.TKasseTests.Bucht';
  /// <summary>Text von cCashPath; Rest ruft niemand.</summary>
  cCash = 'unit Kasse;'#10'interface'#10'type'#10'  TKasse = class'#10'    procedure Buchen;'#10 +
    '    procedure Runden;'#10'  end;'#10'implementation'#10'procedure TKasse.Buchen;'#10'begin'#10'  Runden;'#10 +
    'end;'#10'procedure TKasse.Runden;'#10'begin'#10'  Exit;'#10'end;'#10'procedure Rest;'#10'begin'#10'  Exit;'#10 +
    'end;'#10'end.';
  /// <summary>Text von cStorePath.</summary>
  cStore = 'unit Lager;'#10'interface'#10'type'#10'  TLager = class'#10'    procedure Zaehlen;'#10'  end;'#10 +
    'implementation'#10'procedure TLager.Zaehlen;'#10'begin'#10'  Exit;'#10'end;'#10'end.';
  /// <summary>Text von cTestPath.</summary>
  cTests = 'unit Kasse.Tests;'#10'interface'#10'uses DUnitX.TestFramework;'#10'type'#10'  [TestFixture]'#10 +
    '  TKasseTests = class'#10'  public'#10'    [Test]'#10'    procedure Bucht;'#10'  end;'#10'implementation'#10 +
    'uses Kasse;'#10'procedure TKasseTests.Bucht;'#10'var'#10'  mKasse: TKasse;'#10'begin'#10'  mKasse.Buchen;'#10 +
    'end;'#10'end.';

/// <summary>Voller Name der Datei APath.</summary>
function FullName(const APath: string): string;
begin
  Result := TChangedFiles.FullPath(cRoot, APath);
end;

/// <summary>Liest die drei Units.</summary>
function ReadUnit(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  if SameText(AFileName, FullName(cCashPath)) then
  begin
    AText := cCash;
  end
  else if SameText(AFileName, FullName(cStorePath)) then
  begin
    AText := cStore;
  end
  else if SameText(AFileName, FullName(cTestPath)) then
  begin
    AText := cTests;
  end;
  Result := AText <> '';
end;

procedure TBreakingChangeReachTests.Setup;
var
  mPath: string;
  mText: string;
begin
  FAsksLeft := -1;
  FTickMs := 0;
  FIndex := TSymbolIndex.Create;
  for mPath in TArray<string>.Create(cCashPath, cStorePath, cTestPath) do
  begin
    Assert.IsTrue(ReadUnit(FullName(mPath), mText));
    FIndex.AddUnit(TIndexExtractor.ExtractText(mText, FullName(mPath), nil, nil, True));
  end;
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TBreakingChangeReachTests.TearDown;
begin
  FreeAndNil(FResolver);
  FIndex := nil;
end;

function TBreakingChangeReachTests.Sources: TBreakingChangeReachSources;
var
  mRead: TReferenceReadText;
  mNow: Int64;
begin
  mRead := ReadUnit;
  mNow := 0;
  Result := Default(TBreakingChangeReachSources);
  Result.Current := TCoreAffectedSources.New(FResolver, FIndex, mRead, nil);
  Result.Request.Files := [FullName(cCashPath), FullName(cStorePath), FullName(cTestPath)];
  Result.Request.Options := TImpactOptions.Default;
  Result.Clock :=
    function: Int64
    begin
      Result := mNow;
      Inc(mNow, FTickMs);
    end;
  Result.Cancelled :=
    function: Boolean
    begin
      Result := FAsksLeft = 0;
      if FAsksLeft > 0 then
      begin
        Dec(FAsksLeft);
      end;
    end;
end;

function TBreakingChangeReachTests.Found(const AFile: TBreakingChangeFile; const ABlock: TBreakingChangeBlock):
  string;
begin
  Result := string.Join(';', TBreakingChangeReach.Find(Sources, cRoot, [AFile], [ABlock], [cTestName]));
end;

/// <summary>Datei APath mit einer geänderten Zeile.</summary>
function ChangedFile(const APath: string): TBreakingChangeFile;
begin
  Result := Default(TBreakingChangeFile);
  Result.Path := APath;
  Result.OldLines := ['alt'];
  Result.NewLines := ['neu'];
end;

function TBreakingChangeReachTests.Reached(const APath: string; ALine: Integer): string;
var
  mBlock: TBreakingChangeBlock;
begin
  mBlock := Default(TBreakingChangeBlock);
  mBlock.OldCount := 1;
  mBlock.NewStart := ALine;
  mBlock.NewCount := 1;
  Result := Found(ChangedFile(APath), mBlock);
end;

procedure TBreakingChangeReachTests.KeepsFilesOnThePath;
begin
  Assert.AreEqual(cCashPath, Reached(cCashPath, 10), 'Buchen');
  Assert.AreEqual(cCashPath, Reached(cCashPath, 14), 'Runden');
  Assert.AreEqual(cTestPath, Reached(cTestPath, 16), 'Test');
end;

procedure TBreakingChangeReachTests.DropsUnreachedFile;
begin
  Assert.AreEqual('', Reached(cStorePath, 9));
end;

procedure TBreakingChangeReachTests.FormatConcernsWholeFile;
var
  mFile: TBreakingChangeFile;
  mBlock: TBreakingChangeBlock;
begin
  mFile := ChangedFile(cCashPath);
  mBlock := Default(TBreakingChangeBlock);
  mBlock.NewStart := 18;
  mBlock.NewCount := 1;
  Assert.AreEqual('', Found(mFile, mBlock), 'die geänderte Zeile allein erreicht den Test nicht');
  mFile.OwnFormat := True;
  Assert.AreEqual(cCashPath, Found(mFile, mBlock));
end;

procedure TBreakingChangeReachTests.KeepsWhatCannotBeTraced;
var
  mFile: TBreakingChangeFile;
begin
  Assert.AreEqual('Tests/Daten.json', Reached('Tests/Daten.json', 0));
  Assert.AreEqual('Fremd/X.pas', Reached('Fremd/X.pas', 0));
  mFile := Default(TBreakingChangeFile);
  mFile.Path := cStorePath;
  mFile.OldLines := ['unit Lager;'];
  Assert.AreEqual(cStorePath, Found(mFile, Default(TBreakingChangeBlock)));
end;

procedure TBreakingChangeReachTests.CancelEndsPreselection(AAsks: Integer);
begin
  FAsksLeft := AAsks;
  Assert.AreEqual('', Reached(cCashPath, 10), 'ohne Abbruch bliebe die Datei');
  Assert.AreEqual(0, FAsksLeft);
end;

procedure TBreakingChangeReachTests.ExhaustedTimeKeepsRemainingFiles;
var
  mFiles: TArray<TBreakingChangeFile>;
  mBlocks: TArray<TBreakingChangeBlock>;
  mIndex: Integer;
begin
  SetLength(mFiles, 5);
  SetLength(mBlocks, 5);
  for mIndex := 0 to High(mFiles) do
  begin
    mFiles[mIndex] := ChangedFile(cStorePath);
    mBlocks[mIndex] := Default(TBreakingChangeBlock);
    mBlocks[mIndex].FileIndex := mIndex;
    mBlocks[mIndex].NewStart := 9;
    mBlocks[mIndex].NewCount := 1;
  end;
  Assert.AreEqual(0, Integer(Length(TBreakingChangeReach.Find(Sources, cRoot, mFiles, mBlocks, [cTestName]))));
  // Start, dann ein Blick vor jeder Datei: Die erste ist noch im Limit, danach ist es verbraucht.
  FTickMs := TBreakingChangeReach.cTotalMs div 2 + 1;
  Assert.AreEqual(4, Integer(Length(TBreakingChangeReach.Find(Sources, cRoot, mFiles, mBlocks, [cTestName]))));
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingChangeReachTests);

end.
