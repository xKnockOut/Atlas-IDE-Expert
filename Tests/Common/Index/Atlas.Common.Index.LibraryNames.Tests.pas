/// <summary>Tests für den Abgleich des Namensindex der Bibliothek mit den Dateien (#4020): neue und geänderte Units
/// lesen, unveränderte aus dem bekannten Stand übernehmen, fehlende weglassen, Abbruch; Schnappschuss mit Zeichenmasken
/// und Suche nach einem Namen. Das Dateisystem ist gefälscht. Dazu der Wächter, wer die Namen überhaupt
/// sieht.</summary>
unit Atlas.Common.Index.LibraryNames.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.LibraryNames;

type
  /// <summary>Abgleich mit den Dateien, Schnappschuss und Suche.</summary>
  [TestFixture]
  TLibraryNamesTests = class
  private
    /// <summary>Zahl der gelesenen Units.</summary>
    FReads: Integer;
    /// <summary>Zeitstempel aller Units.</summary>
    FStamp: TDateTime;
    /// <summary>Größe aller Units.</summary>
    FSize: Int64;
    /// <summary>Dateizugriff: U1.pas bis U3.pas mit je einer Routine R1 bis R3, Zeitstempel FStamp und
    /// Größe FSize; Lesen zählt FReads.</summary>
    function Io: TLibraryNameIo;
    /// <summary>Unit-Dateien AUnits unter C:\Lib.</summary>
    function FilesOf(const AUnits: array of string): TArray<TLibraryNameFile>;
    /// <summary>Quelle mit den Unit-Dateien AUnits, ohne Symbole und Cache-Datei.</summary>
    function SourceOf(const AUnits: array of string): TLibraryNameSource;
  public
    /// <summary>Setzt Zähler, Zeitstempel und Größe zurück.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Unbekannte Units werden gelesen.</summary>
    [Test]
    procedure RefreshReadsNewUnits;
    /// <summary>Units mit gleicher Änderungszeit und Größe werden nicht noch einmal gelesen.</summary>
    [Test]
    procedure RefreshKeepsUnchangedUnits;
    /// <summary>Eine andere Änderungszeit liest die Unit neu.</summary>
    [Test]
    procedure RefreshRereadsChangedUnits;
    /// <summary>Eine andere Größe liest die Unit auch bei gleicher Änderungszeit neu (Bibliothek in anderer Fassung
    /// entpackt).</summary>
    [Test]
    procedure RefreshRereadsUnitsOfOtherSize;
    /// <summary>Fehlende Dateien entfallen und zählen als fehlend.</summary>
    [Test]
    procedure RefreshSkipsMissingFiles;
    /// <summary>Nach einem Abbruch wird keine weitere Unit gelesen.</summary>
    [Test]
    procedure RefreshStopsWhenCancelled;
    /// <summary>Include-Dateien findet der Aufbau in den Ordnern aller Units; jede liest er einmal.</summary>
    [Test]
    procedure RefreshReadsIncludeFilesOnce;
    /// <summary>Helfer aller Units, die aus RTL und VCL zuerst.</summary>
    [Test]
    procedure SnapshotListsHelpers;
    /// <summary>Der Schnappschuss enthält jeden Namen mit seiner Zeichenmaske.</summary>
    [Test]
    procedure SnapshotListsEveryNameWithMask;
    /// <summary>Units aus RTL, VCL und FMX stehen vor denen fremder Komponenten.</summary>
    [Test]
    procedure SnapshotListsDelphiUnitsFirst;
    /// <summary>Alle Units mit dem Namen, ohne Groß-/Kleinschreibung, je Unit einmal, Delphi-Units zuerst.</summary>
    [Test]
    procedure FindsDeclaringUnits;
    /// <summary>Regeln, Referenzen und Umbenennen sehen den Namensindex nicht: Nur die hier genannten Units benutzen
    /// ihn.</summary>
    [Test]
    procedure OnlyKnownUnitsSeeLibraryNames;
    /// <summary>Der Schlüssel ändert sich mit der Dateiliste und ist ohne Dateien leer.</summary>
    [Test]
    procedure KeyFollowsTheFiles;
    /// <summary>Projekt-Units und Units nur als .dcu gehören nicht zum Namensindex.</summary>
    [Test]
    procedure FilesOfTakesLibrarySourcesOnly;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Index.NameIndex;

/// <summary>Eintrag des Unit-Dateikatalogs.</summary>
function CatalogEntry(const AUnitName, AFileName: string; ALibrary: Boolean): TUnitFileEntry;
begin
  Result.UnitName := AUnitName;
  Result.FileName := AFileName;
  Result.Library_ := ALibrary;
end;

/// <summary>Unit ohne Datei mit den Routinen ANames.</summary>
function UnitWith(const AUnitName: string; const ANames: array of string): TLibraryNameUnit;
var
  mIndex: Integer;
begin
  Result := Default(TLibraryNameUnit);
  Result.UnitName := AUnitName;
  SetLength(Result.Names, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result.Names[mIndex].Name := ANames[mIndex];
    Result.Names[mIndex].Kind := TIndexSymbolKind.Routine;
  end;
end;

/// <summary>Wurzel des Repositorys über dem Arbeitsverzeichnis oder dem Programm; '' ohne.</summary>
function SourceRoot: string;
var
  mStart, mCandidate: string;
  mLevel: Integer;
begin
  Result := '';
  for mStart in TArray<string>.Create(GetCurrentDir, ExtractFilePath(ParamStr(0))) do
  begin
    mCandidate := ExcludeTrailingPathDelimiter(mStart);
    for mLevel := 0 to 6 do
    begin
      if (Result = '') and TDirectory.Exists(TPath.Combine(mCandidate, 'Packages')) and
        TDirectory.Exists(TPath.Combine(mCandidate, 'Application')) then
      begin
        Result := mCandidate;
      end;
      mCandidate := ExtractFileDir(mCandidate);
    end;
  end;
end;

{ TLibraryNamesTests }

procedure TLibraryNamesTests.Setup;
begin
  FReads := 0;
  FStamp := EncodeDate(2026, 12, 1);
  FSize := 100;
end;

function TLibraryNamesTests.Io: TLibraryNameIo;
begin
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    var
      mName: string;
    begin
      mName := ChangeFileExt(ExtractFileName(AFileName), '');
      Result := mName <> 'U9';
      AText := 'unit ' + mName + '; interface procedure R' + Copy(mName, 2, 1) + '; implementation end.';
      Inc(FReads);
    end;
  Result.FileStat :=
    function(const AFileName: string; out AStamp: TDateTime; out ASize: Int64): Boolean
    begin
      AStamp := FStamp;
      ASize := FSize;
      Result := Pos('U9', AFileName) = 0;
    end;
end;

function TLibraryNamesTests.FilesOf(const AUnits: array of string): TArray<TLibraryNameFile>;
var
  mUnit: string;
  mFile: TLibraryNameFile;
begin
  Result := nil;
  for mUnit in AUnits do
  begin
    mFile.UnitName := mUnit;
    mFile.FileName := 'C:\Lib\' + mUnit + '.pas';
    Result := Result + [mFile];
  end;
end;

function TLibraryNamesTests.SourceOf(const AUnits: array of string): TLibraryNameSource;
begin
  Result := Default(TLibraryNameSource);
  Result.Files := FilesOf(AUnits);
end;

procedure TLibraryNamesTests.RefreshReadsNewUnits;
var
  mUnits: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
begin
  mUnits := TLibraryNameIndex.Refresh(SourceOf(['U1', 'U2']), nil, Io, nil, mStats);
  Assert.AreEqual(2, Integer(Length(mUnits)));
  Assert.AreEqual('U2', mUnits[1].UnitName);
  Assert.AreEqual('R2', mUnits[1].Names[0].Name);
  Assert.AreEqual(100, Integer(mUnits[1].Size));
  Assert.AreEqual(2, mStats.Scanned);
  Assert.AreEqual(2, mStats.Names);
end;

procedure TLibraryNamesTests.RefreshKeepsUnchangedUnits;
var
  mKnown, mUnits: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
begin
  mKnown := TLibraryNameIndex.Refresh(SourceOf(['U1', 'U2']), nil, Io, nil, mStats);
  FReads := 0;
  mUnits := TLibraryNameIndex.Refresh(SourceOf(['U1', 'U2', 'U3']), mKnown, Io, nil, mStats);
  Assert.AreEqual(3, Integer(Length(mUnits)));
  Assert.AreEqual(1, FReads);
  Assert.AreEqual(2, mStats.Reused);
  Assert.AreEqual('R1', mUnits[0].Names[0].Name);
end;

procedure TLibraryNamesTests.RefreshRereadsChangedUnits;
var
  mKnown: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
begin
  mKnown := TLibraryNameIndex.Refresh(SourceOf(['U1']), nil, Io, nil, mStats);
  FReads := 0;
  FStamp := FStamp + 1;
  TLibraryNameIndex.Refresh(SourceOf(['U1']), mKnown, Io, nil, mStats);
  Assert.AreEqual(1, FReads);
  Assert.AreEqual(0, mStats.Reused);
end;

procedure TLibraryNamesTests.RefreshRereadsUnitsOfOtherSize;
var
  mKnown, mUnits: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
begin
  mKnown := TLibraryNameIndex.Refresh(SourceOf(['U1']), nil, Io, nil, mStats);
  // Erkennbar alter Stand: Bliebe er stehen, käme dieser Name zurück.
  mKnown[0].Names[0].Name := 'Alt';
  FSize := 101;
  mUnits := TLibraryNameIndex.Refresh(SourceOf(['U1']), mKnown, Io, nil, mStats);
  Assert.AreEqual(1, mStats.Scanned);
  Assert.AreEqual(0, mStats.Reused);
  Assert.AreEqual('R1', mUnits[0].Names[0].Name);
  Assert.AreEqual(101, Integer(mUnits[0].Size));
end;

procedure TLibraryNamesTests.RefreshSkipsMissingFiles;
var
  mUnits: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
begin
  mUnits := TLibraryNameIndex.Refresh(SourceOf(['U9', 'U1']), nil, Io, nil, mStats);
  Assert.AreEqual(1, Integer(Length(mUnits)));
  Assert.AreEqual('U1', mUnits[0].UnitName);
  Assert.AreEqual(1, mStats.Missing);
end;

procedure TLibraryNamesTests.RefreshStopsWhenCancelled;
var
  mStats: TLibraryNameStats;
begin
  TLibraryNameIndex.Refresh(SourceOf(['U1', 'U2', 'U3']), nil, Io,
    function: Boolean
    begin
      Result := FReads >= 1;
    end, mStats);
  Assert.AreEqual(1, FReads);
  Assert.IsTrue(mStats.Cancelled);
end;

procedure TLibraryNamesTests.RefreshReadsIncludeFilesOnce;
var
  mSource: TLibraryNameSource;
  mIo: TLibraryNameIo;
  mUnits: TArray<TLibraryNameUnit>;
  mStats: TLibraryNameStats;
  mIncludeReads: Integer;
begin
  mIncludeReads := 0;
  mIo := Io;
  mIo.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := True;
      if AFileName.EndsWith('lib.inc') then
      begin
        AText := '{$DEFINE NEU}';
        Inc(mIncludeReads);
      end
      else
      begin
        AText := 'unit U; {$I lib.inc} interface {$IFNDEF NEU}procedure Alt;{$ELSE}procedure Neu;{$ENDIF}'#13#10 +
          'implementation end.';
      end;
    end;
  mSource := SourceOf(['U1', 'U2']);
  mSource.Files[1].FileName := 'C:\Andere\U2.pas';
  mSource.Defines := ['WIN64'];
  mUnits := TLibraryNameIndex.Refresh(mSource, nil, mIo, nil, mStats);
  Assert.AreEqual('Neu', mUnits[0].Names[0].Name);
  Assert.AreEqual('Neu', mUnits[1].Names[0].Name);
  Assert.IsTrue(mIncludeReads in [1, 2], 'je Ordner höchstens einmal');
end;

procedure TLibraryNamesTests.SnapshotListsHelpers;
var
  mUnits: TArray<TLibraryNameUnit>;
  mNames: TLibraryNames;
begin
  mUnits := [UnitWith('FremdA', ['A']), UnitWith('System.Neu', ['B'])];
  SetLength(mUnits[0].Helpers, 2);
  SetLength(mUnits[1].Helpers, 1);
  mNames := TLibraryNameIndex.Snapshot(mUnits);
  Assert.AreEqual(3, Integer(Length(mNames.Helpers)));
  Assert.AreEqual(1, mNames.Helpers[0].UnitPos);
  Assert.AreEqual(0, mNames.Helpers[1].UnitPos);
  Assert.AreEqual(1, mNames.Helpers[2].HelperPos);
end;

procedure TLibraryNamesTests.SnapshotListsEveryNameWithMask;
var
  mNames: TLibraryNames;
  mStats: TLibraryNameStats;
begin
  mNames := TLibraryNameIndex.Snapshot(TLibraryNameIndex.Refresh(SourceOf(['U1', 'U2']), nil, Io, nil, mStats));
  Assert.AreEqual(2, Integer(Length(mNames.Entries)));
  Assert.AreEqual(1, mNames.Entries[1].UnitPos);
  Assert.AreEqual(0, mNames.Entries[1].NamePos);
  Assert.IsTrue(TImportNameIndex.MaskOf('R2') = mNames.Entries[1].Mask);
end;

procedure TLibraryNamesTests.SnapshotListsDelphiUnitsFirst;
var
  mNames: TLibraryNames;
begin
  mNames := TLibraryNameIndex.Snapshot([UnitWith('FremdA', ['A']), UnitWith('System.Neu', ['B', 'C']),
    UnitWith('FremdB', ['D']), UnitWith('Vcl.Neu', ['E'])]);
  Assert.AreEqual(5, Integer(Length(mNames.Entries)));
  Assert.AreEqual(1, mNames.Entries[0].UnitPos);
  Assert.AreEqual(1, mNames.Entries[1].UnitPos);
  Assert.AreEqual(3, mNames.Entries[2].UnitPos);
  Assert.AreEqual(0, mNames.Entries[3].UnitPos);
  Assert.AreEqual(2, mNames.Entries[4].UnitPos);
end;

procedure TLibraryNamesTests.FindsDeclaringUnits;
var
  mNames: TLibraryNames;
begin
  mNames := TLibraryNameIndex.Snapshot([UnitWith('Fremd', ['TBitmap', 'Lade', 'Lade']),
    UnitWith('Vcl.Graphics', ['TBitmap', 'TFont']), UnitWith('Leer', [])]);
  Assert.AreEqual('Vcl.Graphics,Fremd', string.Join(',', TLibraryNameIndex.UnitsDeclaring(mNames, 'tbitmap')));
  Assert.AreEqual('Fremd', string.Join(',', TLibraryNameIndex.UnitsDeclaring(mNames, 'Lade')), 'Überladung einmal');
  Assert.AreEqual('', string.Join(',', TLibraryNameIndex.UnitsDeclaring(mNames, 'TBitmapX')));
  Assert.AreEqual('', string.Join(',', TLibraryNameIndex.UnitsDeclaring(mNames, '')));
  Assert.AreEqual('', string.Join(',', TLibraryNameIndex.UnitsDeclaring(Default(TLibraryNames), 'TBitmap')));
end;

procedure TLibraryNamesTests.OnlyKnownUnitsSeeLibraryNames;
const
  // Wer hier fehlt, sieht den Namensindex nicht. Eine neue Unit gehört nur hinein, wenn sie Vorschläge macht; Regeln,
  // Referenzen und Umbenennen dürfen nie auf Namen aus nicht eingebundenen Units bauen.
  cAllowed: array[0..13] of string = ('Atlas.Common.Index.Contract.pas', 'Atlas.Common.Index.LibraryNames.pas',
    'Atlas.Common.Index.LibraryNameStore.pas', 'Atlas.Common.Completion.Request.pas', 'Lsp.Adapters.Completion.pas',
    'Lsp.Internals.Completion.Hooks.pas', 'Lsp.Internals.CompletionCollector.Imports.pas', 'Lsp.Adapters.WorkspaceSymbols.pas',
    'Core.LibraryNames.Loader.pas', 'Shell.Composition.CodeArea.pas', 'Shell.Composition.CodeActions.pas',
    'Shell.Composition.Navigation.pas', 'Core.UsesContext.pas', 'Lsp.Contract.Completion.pas');
var
  mRoot, mFolder, mFileName, mText, mFound: string;
begin
  mRoot := SourceRoot;
  Assert.AreNotEqual('', mRoot, 'Repository nicht gefunden');
  mFound := '';
  for mFolder in TArray<string>.Create('Packages', 'Application') do
  begin
    for mFileName in TDirectory.GetFiles(TPath.Combine(mRoot, mFolder), '*.pas', TSearchOption.soAllDirectories) do
    begin
      if MatchText(ExtractFileName(mFileName), cAllowed) then
      begin
        Continue;
      end;
      mText := TFile.ReadAllText(mFileName);
      // Mit Groß-/Kleinschreibung (TLibraryNameScan ist nicht gemeint), ebenso wenig eine eigene Klasse gleichen Namens
      // (Rules.Providers.MinimalCase).
      if (mText.Contains('TLibraryNames') or mText.Contains('Atlas.Common.Index.LibraryNames,')) and
        not mText.Contains('TLibraryNames = class') then
      begin
        mFound := mFound + ExtractFileName(mFileName) + ' ';
      end;
    end;
  end;
  Assert.AreEqual('', mFound, 'Namensindex der Bibliothek an unerwarteter Stelle');
end;

procedure TLibraryNamesTests.KeyFollowsTheFiles;
begin
  Assert.AreEqual(TLibraryNameIndex.Key(FilesOf(['U1', 'U2'])), TLibraryNameIndex.Key(FilesOf(['U1', 'U2'])));
  Assert.AreNotEqual(TLibraryNameIndex.Key(FilesOf(['U1', 'U2'])), TLibraryNameIndex.Key(FilesOf(['U1'])));
  Assert.AreEqual('', TLibraryNameIndex.Key(nil));
end;

procedure TLibraryNamesTests.FilesOfTakesLibrarySourcesOnly;
var
  mFiles: TArray<TLibraryNameFile>;
begin
  mFiles := TLibraryNameIndex.FilesOf([CatalogEntry('Haupt', 'C:\P\Haupt.pas', False),
    CatalogEntry('Vcl.Imaging.Jpeg', 'C:\Lib\Vcl.Imaging.Jpeg.dcu', True),
    CatalogEntry('Winapi.ShellAPI', 'C:\Src\Winapi.ShellAPI.PAS', True)]);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual('Winapi.ShellAPI', mFiles[0].UnitName);
  Assert.AreEqual('C:\Src\Winapi.ShellAPI.PAS', mFiles[0].FileName);
end;

end.
