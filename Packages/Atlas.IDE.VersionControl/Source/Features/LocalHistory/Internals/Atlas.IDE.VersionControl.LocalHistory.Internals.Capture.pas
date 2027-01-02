/// <summary>Festhalten im lokalen Verlauf: vergleicht Dateien der Platte mit dem Index und nimmt neue Versionen und
/// Stände auf.</summary>
/// <remarks>
/// Ein Vorgang des lokalen Verlaufs (#4005): Ausgangsstand sichern, Speichern festhalten oder eine Marke setzen. Er
/// arbeitet auf einer eigenen Fassung des Index und legt neue Inhalte ab; schreiben tut den Index die Ablage.
/// - Eine Version gilt ab der Schreibzeit der Datei. Drei Fälle, in denen diese Zeit nicht stimmen kann, bekommen die
///   Zeit, zu der die Änderung auffiel: Die Uhr der Datei geht vor (Netzlaufwerk), die Zeit ist älter als die vorige
///   Version (zurückkopierte Fassung), oder sie liegt nicht nach dem letzten Stand, zu dem die Datei noch anders aussah
///   (dasselbe, oder ein Dateisystem mit ganzen Sekunden). Ältere Stände ändern sich so nie im Nachhinein.
/// - Eine unbekannte Datei kann dagegen vor den letzten Stand gehören: Ihr Speichern kam nach dem Build an.
/// - Eine Marke mit eigener Zeit (im Hintergrund gesetzt) übergeht Dateien, die seitdem geschrieben sind; deren
///   Speichern meldet die IDE selbst, sonst findet es die nächste Marke. Seitdem gelöschte fehlen erst nach der Marke:
///   Wann eine Datei gelöscht wurde, zeigt nur die Schreibzeit ihres Ordners.
/// - Eine unbekannte Datei ist beim ersten Blick keine Änderung, außer eine frühere Marke hat einen anderen Puffertext
///   von ihr: Dann ist sie seitdem geändert.
/// - Liegt der letzte Stand nach jetzt, ist die Uhr zurückgestellt. Neues kommt dann gleich hinter ihn.
/// - Der Stempel aus Schreibzeit und Größe wird vor dem Lesen genommen: Schreibt jemand dazwischen, passt er beim
///   nächsten Mal nicht, und die Datei wird noch einmal gelesen.
/// - Kein Inhalt vor einer Änderung bleibt ohne Stand: Zeigt keiner die bisherige Version, bekommt sie beim Sichern und
///   Speichern einen. Beim Öffnen gemerkte Versionen haben bis dahin keinen.
/// - Fehlt der ganze Ordner (abgezogenes Laufwerk), gilt keine Datei als gelöscht.
/// Nicht lesbare Dateien (gesperrt) bleiben aus und kommen mit der nächsten Marke; Missed nennt sie (#4346).</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.Capture;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Contents,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Filter;

type
  /// <summary>Schreibzeit und Größe einer Datei.</summary>
  TAtlasLocalHistoryStamp = record
    /// <summary>Es gibt die Datei, und beides ist lesbar.</summary>
    Exists: Boolean;
    /// <summary>Schreibzeit auf Millisekunden; 0 ohne Datei.</summary>
    WriteUtc: TDateTime;
    /// <summary>Größe in Byte; 0 ohne Datei.</summary>
    Size: Int64;
    /// <summary>Stempel der Datei AFileName.</summary>
    class function Look(const AFileName: string): TAtlasLocalHistoryStamp; static;
    /// <summary>Ist AOther derselbe Stempel?</summary>
    function SameAs(const AOther: TAtlasLocalHistoryStamp): Boolean;
  end;

  /// <summary>Umgebung eines Vorgangs.</summary>
  TAtlasLocalHistoryScope = record
    /// <summary>Ordner, dessen Dateien zählen.</summary>
    Root: string;
    /// <summary>Regeln für die Auswahl.</summary>
    Rules: TAtlasLocalHistoryRules;
    /// <summary>Uhrzeit des Vorgangs.</summary>
    NowUtc: TDateTime;
  end;

  /// <summary>Ein Vorgang: genau ein Aufruf von Open, Secure, Save oder Mark.</summary>
  TAtlasLocalHistoryCapture = class
  private
    FScope: TAtlasLocalHistoryScope;
    FIndex: TAtlasLocalHistoryIndex;
    /// <summary>Ablage der Inhalte; gehört dem Aufrufer.</summary>
    FContents: TAtlasLocalHistoryContents;
    FFilter: TAtlasLocalHistoryFilter;
    /// <summary>Stelle jeder Datei in FIndex.Files unter ihrem Namen in Kleinbuchstaben: Bei tausenden Dateien wäre
    /// eine Suche durch die Liste je Datei zu langsam.</summary>
    FPlaces: TDictionary<string, Integer>;
    /// <summary>Zeit, zu der eine Änderung auffällt: die der Marke, sonst jetzt; nach einer zurückgestellten Uhr gleich
    /// hinter dem letzten Stand.</summary>
    FFoundUtc: TDateTime;
    FChanged: Boolean;
    FMissed: TArray<string>;
    /// <summary>Der Vorgang legt für ersetzte Versionen ohne Stand einen an.</summary>
    FShowsReplaced: Boolean;
    /// <summary>Stelle der Datei AFileName in FIndex.Files; -1 ohne.</summary>
    function FindFile(const AFileName: string): Integer;
    /// <summary>Kommt die Marke erst nach ihrer Zeit an? Dann kann sich seitdem etwas geändert haben.</summary>
    function IsLate: Boolean;
    /// <summary>Jüngste Version der Datei AFileName auf der Platte; False, wenn der Verlauf keine kennt.</summary>
    function TryKnown(const AFileName: string; out AVersion: TAtlasLocalHistoryVersion): Boolean;
    /// <summary>Zeit, ab der ein neuer Zustand der Datei AFileName mit der Schreibzeit AWriteUtc gilt; AFoundUtc, wenn
    /// die nicht stimmen kann.</summary>
    function StartOf(const AFileName: string; const AWriteUtc, AFoundUtc: TDateTime): TDateTime;
    /// <summary>Legt ABytes ab und liefert eine Version damit, noch ohne Zeiten.</summary>
    function VersionOf(const AHash: string; const ABytes: TBytes): TAtlasLocalHistoryVersion;
    /// <summary>Hat eine Marke vor AVersion einen anderen Puffertext der Datei AFileName, von der der Verlauf sonst
    /// nichts kennt?</summary>
    function DiffersFromBuffer(const AFileName: string; const AVersion: TAtlasLocalHistoryVersion): Boolean;
    /// <summary>Nimmt AVersion auf.</summary>
    procedure Add(const AFileName: string; const AVersion: TAtlasLocalHistoryVersion);
    /// <summary>Zeigt ein Stand eine Version, die seit AFromUtc gilt und die jüngste ihrer Datei ist?</summary>
    function IsShown(const AFromUtc: TDateTime): Boolean;
    /// <summary>Legt für die jüngste Version AVersion einer Datei, die zur Zeit AWriteUtc überschrieben wurde, einen
    /// Stand an, wenn FShowsReplaced gilt und keiner sie zeigt.</summary>
    procedure ShowReplaced(const AVersion: TAtlasLocalHistoryVersion; const AWriteUtc: TDateTime);
    /// <summary>Hält die Datei AFileName fest, wenn sie anders ist als bekannt, und liefert die Zeit der neuen Version;
    /// 0 ohne. ABaseline: Ist die Datei noch unbekannt, ist das ihr Ausgangsstand, außer nach DiffersFromBuffer.
    /// </summary>
    function Take(const AFileName: string; const AStamp: TAtlasLocalHistoryStamp; ABaseline: Boolean): TDateTime;
    /// <summary>Wie Take für eine Datei, die nicht als gespeichert gemeldet ist: nur mit neuem Stempel und nicht, wenn
    /// sie seit der Zeit der Marke geschrieben ist.</summary>
    function Refresh(const AFileName: string): TDateTime;
    /// <summary>Kann es die fehlende Datei AFileName zur Zeit der verspäteten Marke noch gegeben haben? Ja, wenn sich
    /// ihr Ordner seitdem geändert hat; AGoneUtc ist dann dessen Schreibzeit, sonst die Zeit der Marke.</summary>
    function IsGoneLater(const AFileName: string; out AGoneUtc: TDateTime): Boolean;
    /// <summary>Vermerkt, dass es die bekannte Datei AFileName nicht mehr gibt.</summary>
    procedure TakeDeleted(const AFileName: string);
    /// <summary>Gleicht alle bekannten Dateien mit der Platte ab.</summary>
    procedure Compare;
    /// <summary>Formular AForm der eben gespeicherten Unit mit dem Stempel AUnit; Ergebnis wie Take, aber 0, wenn das
    /// der erste Blick auf ein älteres Formular ist.</summary>
    function TakeForm(const AForm: string; const AUnit: TAtlasLocalHistoryStamp): TDateTime;
    /// <summary>Inhalt der Datei AFileName: von der Platte, ohne Datei der letzte im Verlauf; False ohne beide.
    /// </summary>
    function TryLastBytes(const AFileName: string; out ABytes: TBytes): Boolean;
    /// <summary>Text AText in der Kodierung der Datei AFileName; UTF-8 mit BOM, wenn sie ihn nicht fassen kann oder es
    /// keine Datei gibt.</summary>
    function Encoded(const AFileName, AText: string): TBytes;
    /// <summary>Hält den Puffertext ABuffer für die Marke fest, wenn die Datei zu der Zeit anders ist.</summary>
    procedure TakeBuffer(const ABuffer: TAtlasLocalHistoryBuffer);
    /// <summary>Nimmt einen Stand auf und liefert seine Kennung.</summary>
    function AddEntry(AKind: TAtlasLocalHistoryKind; const AText: string; const ATimeUtc: TDateTime): Integer;
    /// <summary>AFileNames in der Schreibweise des Index, nur was zum Verlauf gehört.</summary>
    function Accepted(const AFileNames: TArray<string>): TArray<string>;
    /// <summary>AFileNames und die Formulare dazu, nur was zum Verlauf gehört.</summary>
    function WithForms(const AFileNames: TArray<string>): TArray<string>;
    /// <summary>Gleicht AFileNames und die Formulare dazu ab.</summary>
    procedure RefreshAll(const AFileNames: TArray<string>);
  public
    /// <summary>Vorgang auf einer eigenen Fassung von AIndex.</summary>
    constructor Create(const AScope: TAtlasLocalHistoryScope; const AIndex: TAtlasLocalHistoryIndex;
      AContents: TAtlasLocalHistoryContents);
    destructor Destroy; override;
    /// <summary>Merkt die geöffneten Dateien AFiles ohne Stand (IAtlasLocalHistory.RecordOpened).</summary>
    procedure Open(const AFiles: TArray<string>);
    /// <summary>Sichert AFiles vor ihrer ersten Änderung (IAtlasLocalHistory.SecureBaseline).</summary>
    function Secure(const AFiles: TArray<string>): Integer;
    /// <summary>Hält die gespeicherten Dateien AFiles fest (IAtlasLocalHistory.RecordSaved).</summary>
    function Save(const AFiles: TArray<string>): Integer;
    /// <summary>Setzt die Marke AMark (IAtlasLocalHistory.SetMark).</summary>
    function Mark(const AMark: TAtlasLocalHistoryMark): Integer;
    /// <summary>Index nach dem Vorgang.</summary>
    property Index: TAtlasLocalHistoryIndex read FIndex;
    /// <summary>Der Vorgang hat den Index geändert.</summary>
    property Changed: Boolean read FChanged;
    /// <summary>Vorhandene Dateien, deren Inhalt der Vorgang nicht festhalten konnte.</summary>
    property Missed: TArray<string> read FMissed;
  end;

implementation

uses
  System.Math,
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.Text.Hashes,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Files.EncodingDefault,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Model;

const
  /// <summary>Eine Millisekunde.</summary>
  cMillisecond = 1 / MSecsPerDay;
  /// <summary>Unit und Formular eines Speicherns liegen höchstens so weit auseinander (zehn Sekunden).</summary>
  cSameSave = 10 / SecsPerDay;
  /// <summary>Liegt der letzte Stand so weit nach jetzt, ist die Uhr zurückgestellt (eine Sekunde). Stände im selben
  /// Augenblick weichen einander nur um Millisekunden aus.</summary>
  cClockSetBack = 1 / SecsPerDay;

{ TAtlasLocalHistoryStamp }

class function TAtlasLocalHistoryStamp.Look(const AFileName: string): TAtlasLocalHistoryStamp;
begin
  Result := Default(TAtlasLocalHistoryStamp);
  try
    if TFile.Exists(AFileName) and TTextFiles.LastWriteUtc(AFileName, Result.WriteUtc) then
    begin
      Result.WriteUtc := TAtlasLocalHistoryModel.Normalized(Result.WriteUtc);
      Result.Size := TFile.GetSize(AFileName);
      Result.Exists := True;
    end;
  except
    on E: Exception do
    begin
      // Gerade gelöscht oder kein gültiger Name.
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := Default(TAtlasLocalHistoryStamp);
    end;
  end;
end;

function TAtlasLocalHistoryStamp.SameAs(const AOther: TAtlasLocalHistoryStamp): Boolean;
begin
  Result := (Exists = AOther.Exists) and (WriteUtc = AOther.WriteUtc) and (Size = AOther.Size);
end;

/// <summary>Liest den Text der Datei AFileName; False, wenn sie nicht lesbar, zu groß oder kein Text ist.</summary>
function TryReadText(const AFileName: string; out ABytes: TBytes): Boolean;
begin
  Result := TAtlasTextFile.TryReadAllBytes(AFileName, ABytes) and
    (Length(ABytes) <= TAtlasLocalHistoryFilter.cMaxFileBytes) and TAtlasLocalHistoryFilter.IsText(ABytes);
end;

{ TAtlasLocalHistoryCapture }

constructor TAtlasLocalHistoryCapture.Create(const AScope: TAtlasLocalHistoryScope;
  const AIndex: TAtlasLocalHistoryIndex; AContents: TAtlasLocalHistoryContents);
var
  mAt: Integer;
begin
  inherited Create;
  FScope := AScope;
  FIndex := TAtlasLocalHistoryModel.Detached(AIndex);
  FContents := AContents;
  FFilter := TAtlasLocalHistoryFilter.Create(AScope.Root, AScope.Rules);
  FPlaces := TDictionary<string, Integer>.Create(Length(AIndex.Files));
  for mAt := 0 to High(AIndex.Files) do
  begin
    FPlaces.AddOrSetValue(TPathKeys.KeyOf(AIndex.Files[mAt].FileName), mAt);
  end;
  FFoundUtc := AScope.NowUtc;
  if FIndex.Entries <> nil then
  begin
    FFoundUtc := Max(FFoundUtc, FIndex.Entries[High(FIndex.Entries)].TimeUtc + cMillisecond);
  end;
end;

destructor TAtlasLocalHistoryCapture.Destroy;
begin
  FPlaces.Free;
  FFilter.Free;
  inherited Destroy;
end;

function TAtlasLocalHistoryCapture.FindFile(const AFileName: string): Integer;
begin
  if not FPlaces.TryGetValue(TPathKeys.KeyOf(AFileName), Result) then
  begin
    Result := -1;
  end;
end;

function TAtlasLocalHistoryCapture.IsLate: Boolean;
begin
  Result := FFoundUtc < FScope.NowUtc;
end;

function TAtlasLocalHistoryCapture.TryKnown(const AFileName: string; out AVersion: TAtlasLocalHistoryVersion): Boolean;
var
  mFile: Integer;
begin
  AVersion := Default(TAtlasLocalHistoryVersion);
  mFile := FindFile(AFileName);
  Result := (mFile >= 0) and TAtlasLocalHistoryModel.TryNewest(FIndex.Files[mFile], AVersion);
end;

function TAtlasLocalHistoryCapture.StartOf(const AFileName: string;
  const AWriteUtc, AFoundUtc: TDateTime): TDateTime;
var
  mNewest: TAtlasLocalHistoryVersion;
  mProven: TDateTime;
begin
  Result := Min(AWriteUtc, AFoundUtc);
  if TryKnown(AFileName, mNewest) then
  begin
    mProven := mNewest.ValidFrom;
    if FIndex.Entries <> nil then
    begin
      mProven := Max(mProven, FIndex.Entries[High(FIndex.Entries)].TimeUtc);
    end;
    if Result <= mProven then
    begin
      Result := Max(AFoundUtc, mNewest.ValidFrom + cMillisecond);
    end;
  end;
  Result := TAtlasLocalHistoryModel.FreeTime(FIndex, Result);
end;

function TAtlasLocalHistoryCapture.VersionOf(const AHash: string; const ABytes: TBytes): TAtlasLocalHistoryVersion;
begin
  Result := Default(TAtlasLocalHistoryVersion);
  Result.Hash := AHash;
  Result.Size := Length(ABytes);
  Result.PackedSize := FContents.Put(AHash, ABytes);
end;

function TAtlasLocalHistoryCapture.DiffersFromBuffer(const AFileName: string;
  const AVersion: TAtlasLocalHistoryVersion): Boolean;
var
  mFile, mAt: Integer;
begin
  Result := False;
  mFile := FindFile(AFileName);
  if mFile >= 0 then
  begin
    mAt := High(FIndex.Files[mFile].Versions);
    while (mAt >= 0) and (FIndex.Files[mFile].Versions[mAt].ValidFrom > AVersion.ValidFrom) do
    begin
      Dec(mAt);
    end;
    Result := (mAt >= 0) and (FIndex.Files[mFile].Versions[mAt].Hash <> AVersion.Hash);
  end;
end;

procedure TAtlasLocalHistoryCapture.Add(const AFileName: string; const AVersion: TAtlasLocalHistoryVersion);
var
  mFile: Integer;
begin
  mFile := FindFile(AFileName);
  if mFile < 0 then
  begin
    mFile := TAtlasLocalHistoryModel.AddFile(FIndex, AFileName);
    FPlaces.Add(TPathKeys.KeyOf(AFileName), mFile);
  end;
  TAtlasLocalHistoryModel.AddVersion(FIndex, mFile, AVersion);
  FChanged := True;
end;

function TAtlasLocalHistoryCapture.IsShown(const AFromUtc: TDateTime): Boolean;
begin
  Result := TAtlasLocalHistoryModel.FirstFrom(FIndex.Entries, AFromUtc) < Length(FIndex.Entries);
end;

procedure TAtlasLocalHistoryCapture.ShowReplaced(const AVersion: TAtlasLocalHistoryVersion;
  const AWriteUtc: TDateTime);
var
  mTime: TDateTime;
begin
  if not FShowsReplaced or AVersion.Deleted or IsShown(AVersion.ValidFrom) then
  begin
    Exit;
  end;
  mTime := Min(AWriteUtc, FFoundUtc) - cMillisecond;
  if mTime < AVersion.ValidFrom then
  begin
    // Eine zurückkopierte Fassung: Ihre Zeit sagt nicht, wie lange die bisherige galt.
    mTime := FFoundUtc;
  end;
  AddEntry(TAtlasLocalHistoryKind.Baseline, '', TAtlasLocalHistoryModel.FreeTime(FIndex, mTime));
end;

function TAtlasLocalHistoryCapture.Take(const AFileName: string; const AStamp: TAtlasLocalHistoryStamp;
  ABaseline: Boolean): TDateTime;
var
  mNewest, mVersion: TAtlasLocalHistoryVersion;
  mKnown: Boolean;
  mBytes: TBytes;
  mHash: string;
begin
  Result := 0;
  if not AStamp.Exists then
  begin
    Exit;
  end;
  if (AStamp.Size > TAtlasLocalHistoryFilter.cMaxFileBytes) or not TryReadText(AFileName, mBytes) then
  begin
    FMissed := FMissed + [AFileName];
    Exit;
  end;
  mKnown := TryKnown(AFileName, mNewest);
  mHash := TTextHashes.Sha256(mBytes);
  if mKnown and (mNewest.Hash = mHash) then
  begin
    // Nur neu geschrieben: Der Stempel erspart das nächste Lesen.
    if mNewest.SeenUtc <> AStamp.WriteUtc then
    begin
      TAtlasLocalHistoryModel.SetSeen(FIndex, FindFile(AFileName), AStamp.WriteUtc);
      FChanged := True;
    end;
    Exit;
  end;
  if mKnown then
  begin
    ShowReplaced(mNewest, AStamp.WriteUtc);
  end;
  mVersion := VersionOf(mHash, mBytes);
  mVersion.SeenUtc := AStamp.WriteUtc;
  mVersion.ValidFrom := StartOf(AFileName, AStamp.WriteUtc, FFoundUtc);
  mVersion.Baseline := ABaseline and not mKnown and not DiffersFromBuffer(AFileName, mVersion);
  Add(AFileName, mVersion);
  Result := mVersion.ValidFrom;
end;

function TAtlasLocalHistoryCapture.Refresh(const AFileName: string): TDateTime;
var
  mStamp: TAtlasLocalHistoryStamp;
  mNewest: TAtlasLocalHistoryVersion;
  mLater: Boolean;
begin
  Result := 0;
  mStamp := TAtlasLocalHistoryStamp.Look(AFileName);
  // Eine Zeit nach jetzt sagt nur, dass die Uhr der Datei vorgeht.
  mLater := IsLate and (mStamp.WriteUtc >= FFoundUtc) and (mStamp.WriteUtc <= FScope.NowUtc);
  if not mLater and (not TryKnown(AFileName, mNewest) or (mNewest.SeenUtc <> mStamp.WriteUtc) or
    (mNewest.Size <> mStamp.Size)) then
  begin
    Result := Take(AFileName, mStamp, True);
  end;
end;

function TAtlasLocalHistoryCapture.IsGoneLater(const AFileName: string; out AGoneUtc: TDateTime): Boolean;
var
  mFolder: string;
  mChangedUtc: TDateTime;
begin
  AGoneUtc := FFoundUtc;
  Result := False;
  if IsLate then
  begin
    mFolder := ExtractFileDir(AFileName);
    // Mit dem Ordner gelöscht: Dann ist der darüber geändert.
    while (Length(mFolder) > Length(FScope.Root)) and not TDirectory.Exists(mFolder) do
    begin
      mFolder := ExtractFileDir(mFolder);
    end;
    if not TTextFiles.LastWriteUtc(mFolder, mChangedUtc) then
    begin
      mChangedUtc := FScope.NowUtc;
    end;
    mChangedUtc := TAtlasLocalHistoryModel.Normalized(mChangedUtc);
    Result := mChangedUtc >= FFoundUtc;
    if Result then
    begin
      AGoneUtc := Max(FFoundUtc + cMillisecond, mChangedUtc);
    end;
  end;
end;

procedure TAtlasLocalHistoryCapture.TakeDeleted(const AFileName: string);
var
  mNewest, mVersion: TAtlasLocalHistoryVersion;
  mGoneUtc, mFoundUtc: TDateTime;
begin
  if TryKnown(AFileName, mNewest) and not mNewest.Deleted then
  begin
    mFoundUtc := FFoundUtc;
    if IsGoneLater(AFileName, mGoneUtc) then
    begin
      mFoundUtc := FScope.NowUtc;
    end;
    mVersion := Default(TAtlasLocalHistoryVersion);
    mVersion.Deleted := True;
    mVersion.ValidFrom := StartOf(AFileName, mGoneUtc, mFoundUtc);
    Add(AFileName, mVersion);
  end;
end;

procedure TAtlasLocalHistoryCapture.Compare;
var
  mAt: Integer;
  mName: string;
begin
  if not TDirectory.Exists(FScope.Root) then
  begin
    Exit;
  end;
  // Neue Versionen ändern die Reihenfolge der Dateien nicht.
  for mAt := 0 to High(FIndex.Files) do
  begin
    mName := FIndex.Files[mAt].FileName;
    if not FFilter.Accepts(mName) then
    begin
      Continue;
    end;
    if TFile.Exists(mName) then
    begin
      Refresh(mName);
    end
    else
    begin
      TakeDeleted(mName);
    end;
  end;
end;

function TAtlasLocalHistoryCapture.TakeForm(const AForm: string; const AUnit: TAtlasLocalHistoryStamp): TDateTime;
var
  mStamp: TAtlasLocalHistoryStamp;
  mNewest: TAtlasLocalHistoryVersion;
  mOld: Boolean;
begin
  mStamp := TAtlasLocalHistoryStamp.Look(AForm);
  // Beim ersten Blick zählt ein Formular nur als gespeichert, wenn es mit der Unit geschrieben ist.
  mOld := not TryKnown(AForm, mNewest) and (mStamp.WriteUtc < AUnit.WriteUtc - cSameSave);
  Result := Take(AForm, mStamp, mOld);
  if mOld then
  begin
    Result := 0;
  end;
end;

function TAtlasLocalHistoryCapture.TryLastBytes(const AFileName: string; out ABytes: TBytes): Boolean;
var
  mFile, mAt: Integer;
begin
  Result := TAtlasTextFile.TryReadAllBytes(AFileName, ABytes);
  mFile := FindFile(AFileName);
  if not Result and (mFile >= 0) then
  begin
    mAt := High(FIndex.Files[mFile].Versions);
    while not Result and (mAt >= 0) do
    begin
      Result := FContents.TryGet(FIndex.Files[mFile].Versions[mAt].Hash, ABytes);
      Dec(mAt);
    end;
  end;
end;

function TAtlasLocalHistoryCapture.Encoded(const AFileName, AText: string): TBytes;
var
  mCodePage: Integer;
  mBytes: TBytes;
  mContent: TAtlasTextFileContent;
begin
  mContent := Default(TAtlasTextFileContent);
  mContent.Encoding := TAtlasTextEncoding.Utf8Bom;
  mCodePage := TAtlasEncodingDefault.CodePageFor(AFileName);
  if TryLastBytes(AFileName, mBytes) then
    try
      mContent := TAtlasTextFile.Decode(mBytes, mCodePage);
    except
      on EEncodingError do
      begin
        // BOM, aber kein gültiges UTF-8: Die Marke braucht nur den Puffertext.
        mContent.Encoding := TAtlasTextEncoding.Utf8Bom;
      end;
    end;
  mContent.Text := AText;
  Result := TAtlasTextFile.Encode(mContent);
  if TAtlasTextFile.Decode(Result, mCodePage).Text <> AText then
  begin
    mContent.Encoding := TAtlasTextEncoding.Utf8Bom;
    Result := TAtlasTextFile.Encode(mContent);
  end;
end;

procedure TAtlasLocalHistoryCapture.TakeBuffer(const ABuffer: TAtlasLocalHistoryBuffer);
var
  mBytes: TBytes;
  mName, mHash: string;
  mFile: Integer;
  mVersion: TAtlasLocalHistoryVersion;
begin
  mName := ABuffer.FileName.Replace('/', PathDelim);
  if not FFilter.Accepts(mName) then
  begin
    Exit;
  end;
  mBytes := Encoded(mName, ABuffer.Text);
  if Length(mBytes) > TAtlasLocalHistoryFilter.cMaxFileBytes then
  begin
    Exit;
  end;
  mHash := TTextHashes.Sha256(mBytes);
  mFile := FindFile(mName);
  if (mFile < 0) or not TAtlasLocalHistoryModel.TryVersionAt(FIndex.Files[mFile], FFoundUtc, mVersion) or
    (mVersion.Hash <> mHash) then
  begin
    mVersion := VersionOf(mHash, mBytes);
    mVersion.ValidFrom := FFoundUtc;
    mVersion.FromBuffer := True;
    Add(mName, mVersion);
  end;
end;

function TAtlasLocalHistoryCapture.AddEntry(AKind: TAtlasLocalHistoryKind; const AText: string;
  const ATimeUtc: TDateTime): Integer;
begin
  Result := TAtlasLocalHistoryModel.AddEntry(FIndex, AKind, AText, ATimeUtc);
  FChanged := True;
end;

function TAtlasLocalHistoryCapture.Accepted(const AFileNames: TArray<string>): TArray<string>;
var
  mName: string;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AFileNames));
  mCount := 0;
  for mName in AFileNames do
  begin
    if FFilter.Accepts(mName) then
    begin
      Result[mCount] := mName.Replace('/', PathDelim);
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TAtlasLocalHistoryCapture.WithForms(const AFileNames: TArray<string>): TArray<string>;
var
  mFile: string;
begin
  Result := nil;
  for mFile in Accepted(AFileNames) do
  begin
    Result := Result + [mFile] + Accepted(TAtlasLocalHistoryFilter.FormsOf(mFile));
  end;
end;

procedure TAtlasLocalHistoryCapture.RefreshAll(const AFileNames: TArray<string>);
var
  mFile: string;
begin
  for mFile in WithForms(AFileNames) do
  begin
    Refresh(mFile);
  end;
end;

procedure TAtlasLocalHistoryCapture.Open(const AFiles: TArray<string>);
begin
  RefreshAll(AFiles);
end;

function TAtlasLocalHistoryCapture.Secure(const AFiles: TArray<string>): Integer;
var
  mFile: string;
  mNewest: TDateTime;
  mVersion: TAtlasLocalHistoryVersion;
begin
  Result := 0;
  FShowsReplaced := True;
  RefreshAll(AFiles);
  mNewest := 0;
  for mFile in WithForms(AFiles) do
  begin
    if TryKnown(mFile, mVersion) and not mVersion.Deleted then
    begin
      mNewest := Max(mNewest, mVersion.ValidFrom);
    end;
  end;
  if (mNewest > 0) and not IsShown(mNewest) then
  begin
    Result := AddEntry(TAtlasLocalHistoryKind.Baseline, '', TAtlasLocalHistoryModel.FreeTime(FIndex, FFoundUtc));
  end;
end;

function TAtlasLocalHistoryCapture.Save(const AFiles: TArray<string>): Integer;
var
  mFile, mForm: string;
  mStamp: TAtlasLocalHistoryStamp;
  mNewest: TDateTime;
begin
  Result := 0;
  mNewest := 0;
  FShowsReplaced := True;
  for mFile in Accepted(AFiles) do
  begin
    mStamp := TAtlasLocalHistoryStamp.Look(mFile);
    mNewest := Max(mNewest, Take(mFile, mStamp, False));
    for mForm in Accepted(TAtlasLocalHistoryFilter.FormsOf(mFile)) do
    begin
      mNewest := Max(mNewest, TakeForm(mForm, mStamp));
    end;
  end;
  if mNewest > 0 then
  begin
    Result := AddEntry(TAtlasLocalHistoryKind.Saved, '', mNewest);
  end;
end;

function TAtlasLocalHistoryCapture.Mark(const AMark: TAtlasLocalHistoryMark): Integer;
var
  mBuffer: TAtlasLocalHistoryBuffer;
begin
  // Nach einer zurückgestellten Uhr läge auch das Ereignis vor Ständen, die es vor ihm gab.
  if (AMark.TimeUtc <> 0) and (FFoundUtc - FScope.NowUtc < cClockSetBack) then
  begin
    FFoundUtc := AMark.TimeUtc;
  end;
  FFoundUtc := TAtlasLocalHistoryModel.FreeTime(FIndex, FFoundUtc);
  Compare;
  RefreshAll(AMark.Files);
  for mBuffer in AMark.Buffers do
  begin
    // Der Stand auf der Platte zuerst: Er gilt vor und nach der Marke.
    RefreshAll(TArray<string>.Create(mBuffer.FileName));
    TakeBuffer(mBuffer);
  end;
  Result := AddEntry(AMark.Kind, AMark.Text, FFoundUtc);
end;

end.
