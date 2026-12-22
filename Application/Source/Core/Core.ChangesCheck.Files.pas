/// <summary>Dateien eines Laufs der Prüfung der Änderungen (#2585): alle Änderungen, die davon betroffenen Units und
/// ihre geänderten Zeilen.</summary>
/// <remarks>
/// Host-Rolle Core: Aus den Änderungen der Versionsverwaltung wird die Dateiliste eines Laufs. Welche Quelltexte zu
/// prüfen sind, entscheidet dieselbe Auswahl wie bei --check --diff (TChangedFiles), nur dass eine geänderte Projekt-
/// oder Konfigurationsdatei nicht alle wählt; geänderte Formulare, Include- und Projektdateien zählen wie dort für
/// Konfliktmarken. Alles andere steht ungeprüft in der Liste. Ein ungespeicherter Text ist eine Änderung, wenn die
/// Versionsverwaltung die Datei kennt; seine Zeilen vergleicht der Lauf mit dem Basistext.</remarks>
unit Core.ChangesCheck.Files;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Findings.Contract,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.JsonRpc.Contract,
  Core.ChangesCheck.Buffers,
  Core.VersionControlChanges;

type
  /// <summary>Eine Datei des Laufs mit dem Text, der geprüft wird.</summary>
  TChangesRunFile = record
    FileName: string;
    /// <summary>Pfad im verglichenen Stand bei Renamed, sonst ''.</summary>
    OldFileName: string;
    Kind: THotspotChangeKind;
    /// <summary>Wird die Datei geprüft?</summary>
    Checked: Boolean;
    /// <summary>Text zu Beginn des Laufs, aus dem Editor oder von der Platte; '' ungeprüft.</summary>
    Text: string;
    /// <summary>Geänderte Zeilen von Text; nur im Lauf mit geänderten Zeilen.</summary>
    Lines: TChangedLines;
    /// <summary>Treffer, die nicht aus dem Text kommen (co-change-missing).</summary>
    Related: TArray<TRuleFinding>;
  end;

  /// <summary>Baut die Dateiliste eines Laufs.</summary>
  TChangesFiles = class
  private
    FVcs: TVcsChanges;
    FBuffers: TChangesBuffers;
    FWithLines: Boolean;
    FItems: TArray<TChangesRunFile>;
    /// <summary>Platz je Datei in FItems, Schlüssel aus TChangesBuffers.KeyOf.</summary>
    FSlots: TDictionary<string, Integer>;
    FChanged: TArray<string>;
    /// <summary>Nimmt AFileName auf; für eine Datei, die schon in der Liste steht, gelten beide Änderungen.</summary>
    procedure Add(const AFileName, AOldFileName: string; AKind: THotspotChangeKind);
    /// <summary>Nimmt die ungespeicherten Dateien auf, die noch nicht als geändert gelten.</summary>
    procedure AddUnsaved;
    /// <summary>Zu prüfende Dateien: Units aus ACandidates und geänderte Begleitdateien.</summary>
    function SelectedOf(const ACandidates: TArray<string>; const ACancellation: IJsonRpcCancellationToken):
      TArray<string>;
    /// <summary>Liest Text und Zeilen der Datei AFileName, die geprüft wird.</summary>
    procedure Read(const AFileName: string);
    /// <summary>Text von AFile im verglichenen Stand; False, wenn es ihn dort nicht gibt.</summary>
    function BaseOf(const AFile: TChangesRunFile; out AText: string): Boolean;
    /// <summary>Geänderte Zeilen des Texts von AFile.</summary>
    function LinesOf(const AFile: TChangesRunFile): TChangedLines;
    /// <summary>Pfad unter der Wurzel der Arbeitskopie mit "/"; False außerhalb.</summary>
    function RelativeOf(const AFileName: string; out ARelative: string): Boolean;
  public
    /// <summary>AVcs: geladene Änderungen, ABuffers: Texte des Editors, beide nur geliehen; AWithLines: mit geänderten
    /// Zeilen.</summary>
    constructor Create(AVcs: TVcsChanges; ABuffers: TChangesBuffers; AWithLines: Boolean);
    destructor Destroy; override;
    /// <summary>Beendet den Lauf mit einer Ausnahme, wenn die Anfrage zu ACancellation (nil = nie) nicht mehr gilt.
    /// </summary>
    class procedure StopIfCancelled(const ACancellation: IJsonRpcCancellationToken); static;
    /// <summary>Alle Änderungen und die davon betroffenen Quelltexte aus ACandidates (volle Pfade), nach Pfad sortiert.
    /// Ein Abbruch über ACancellation (nil = nie) kommt zwischen den Dateien als Ausnahme.</summary>
    function Take(const ACandidates: TArray<string>; const ACancellation: IJsonRpcCancellationToken):
      TArray<TChangesRunFile>;
    /// <summary>Geänderte Dateien, die es gibt, samt ungespeicherten; erst nach Take.</summary>
    property Changed: TArray<string> read FChanged;
    /// <summary>Dateien aus Changed, wegen derer --check alle prüfen würde, relativ zur Wurzel mit "/".</summary>
    function Widened: TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Defaults,
  Atlas.Common.Documents.ConflictFiles,
  Atlas.VersionControl.Repository.Detection;

const
  /// <summary>Art der Änderung in der Antwort.</summary>
  cKinds: array[TChangedFileKind] of THotspotChangeKind = (THotspotChangeKind.Modified, THotspotChangeKind.Added,
    THotspotChangeKind.Deleted, THotspotChangeKind.Renamed);

/// <summary>Reihenfolge nach Pfad ohne Groß-/Kleinschreibung, bei Gleichstand mit.</summary>
function CompareFiles(const ALeft, ARight: TChangesRunFile): Integer;
begin
  Result := CompareText(ALeft.FileName, ARight.FileName);
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.FileName, ARight.FileName);
  end;
end;

{ TChangesFiles }

constructor TChangesFiles.Create(AVcs: TVcsChanges; ABuffers: TChangesBuffers; AWithLines: Boolean);
begin
  inherited Create;
  FVcs := AVcs;
  FBuffers := ABuffers;
  FWithLines := AWithLines;
  FSlots := TDictionary<string, Integer>.Create;
end;

destructor TChangesFiles.Destroy;
begin
  FSlots.Free;
  inherited Destroy;
end;

class procedure TChangesFiles.StopIfCancelled(const ACancellation: IJsonRpcCancellationToken);
begin
  if ACancellation <> nil then
  begin
    ACancellation.ThrowIfCancellationRequested;
  end;
end;

procedure TChangesFiles.Add(const AFileName, AOldFileName: string; AKind: THotspotChangeKind);
var
  mFile: TChangesRunFile;
  mSlot: Integer;
begin
  // svn nennt neue Ordner, git geänderte Submodule.
  if TDirectory.Exists(AFileName) then
  begin
    Exit;
  end;
  if FSlots.TryGetValue(TChangesBuffers.KeyOf(AFileName), mSlot) then
  begin
    // Aus der Versionsverwaltung genommen und wieder da.
    if FItems[mSlot].Kind <> AKind then
    begin
      FItems[mSlot].Kind := THotspotChangeKind.Modified;
    end;
    Exit;
  end;
  mFile := Default(TChangesRunFile);
  mFile.FileName := AFileName;
  mFile.OldFileName := AOldFileName;
  mFile.Kind := AKind;
  FSlots.Add(TChangesBuffers.KeyOf(AFileName), Length(FItems));
  FItems := FItems + [mFile];
end;

procedure TChangesFiles.AddUnsaved;
var
  mFileName, mRelative, mBase: string;
begin
  for mFileName in FBuffers.Unsaved do
  begin
    // Ohne Basistext kennt die Versionsverwaltung die Datei nicht (ignoriert); neue nennt sie selbst.
    if not FSlots.ContainsKey(TChangesBuffers.KeyOf(mFileName)) and RelativeOf(mFileName, mRelative) and
      FVcs.BaseText(mFileName, mBase) then
    begin
      Add(mFileName, '', THotspotChangeKind.Modified);
      FChanged := FChanged + [mFileName];
    end;
  end;
end;

function TChangesFiles.SelectedOf(const ACandidates: TArray<string>;
  const ACancellation: IJsonRpcCancellationToken): TArray<string>;
var
  mFileName: string;
begin
  Result := TChangedFiles.SelectAffected(FChanged, ACandidates,
    function(const AFileName: string): TArray<string>
    var
      mText: string;
    begin
      StopIfCancelled(ACancellation);
      Result := nil;
      if FBuffers.Read(AFileName, mText) then
      begin
        Result := TChangedFiles.IncludeNames(mText);
      end;
    end);
  for mFileName in FChanged do
  begin
    if TConflictFiles.IsCompanion(mFileName) then
    begin
      Result := Result + [mFileName];
    end;
  end;
end;

procedure TChangesFiles.Read(const AFileName: string);
var
  mSlot: Integer;
begin
  // Die Unit zu einem geänderten Formular oder einer Include-Datei steht noch nicht in der Liste.
  if not FSlots.ContainsKey(TChangesBuffers.KeyOf(AFileName)) then
  begin
    Add(AFileName, '', THotspotChangeKind.Modified);
  end;
  if FSlots.TryGetValue(TChangesBuffers.KeyOf(AFileName), mSlot) then
  begin
    FItems[mSlot].Checked := FBuffers.Read(AFileName, FItems[mSlot].Text);
    if FItems[mSlot].Checked and FWithLines then
    begin
      FItems[mSlot].Lines := LinesOf(FItems[mSlot]);
    end;
  end;
end;

function TChangesFiles.BaseOf(const AFile: TChangesRunFile; out AText: string): Boolean;
begin
  Result := (AFile.OldFileName <> '') and FVcs.BaseText(AFile.OldFileName, AText);
  if not Result then
  begin
    // Auch bei Added: Zu einer Kopie (svn copy) kennt SVN den Text unter dem neuen Namen.
    Result := FVcs.BaseText(AFile.FileName, AText);
  end;
end;

function TChangesFiles.LinesOf(const AFile: TChangesRunFile): TChangedLines;
var
  mBase, mRelative: string;
begin
  if not FBuffers.IsUnsaved(AFile.FileName) then
  begin
    // Ohne Eintrag hat die Datei keine geänderte Zeile und Result keinen Bereich.
    TChangedFiles.LinesOf(FVcs.Lines, FVcs.RepoRoot, AFile.FileName, Result);
    Exit;
  end;
  RelativeOf(AFile.FileName, mRelative);
  if BaseOf(AFile, mBase) then
  begin
    Result := TChangedFiles.LinesBetween(mRelative, mBase, AFile.Text);
  end
  else
  begin
    Result := TChangedFiles.WholeFile(mRelative);
  end;
end;

function TChangesFiles.RelativeOf(const AFileName: string; out ARelative: string): Boolean;
begin
  Result := TAtlasVcsDetection.RelativePath(FVcs.RepoRoot, AFileName, ARelative);
end;

function TChangesFiles.Take(const ACandidates: TArray<string>; const ACancellation: IJsonRpcCancellationToken):
  TArray<TChangesRunFile>;
var
  mItem: TChangedFile;
  mFileName: string;
begin
  FItems := nil;
  FSlots.Clear;
  FChanged := FVcs.Files;
  for mItem in FVcs.Items do
  begin
    Add(mItem.Path, mItem.OldPath, cKinds[mItem.Kind]);
  end;
  AddUnsaved;
  for mFileName in SelectedOf(ACandidates, ACancellation) do
  begin
    StopIfCancelled(ACancellation);
    Read(mFileName);
  end;
  Result := FItems;
  TArray.Sort<TChangesRunFile>(Result, TComparer<TChangesRunFile>.Construct(CompareFiles));
end;

function TChangesFiles.Widened: TArray<string>;
var
  mFileName, mRelative: string;
begin
  Result := nil;
  for mFileName in TChangedFiles.Widening(FChanged) do
  begin
    if RelativeOf(mFileName, mRelative) then
    begin
      Result := Result + [mRelative];
    end;
  end;
end;

end.
