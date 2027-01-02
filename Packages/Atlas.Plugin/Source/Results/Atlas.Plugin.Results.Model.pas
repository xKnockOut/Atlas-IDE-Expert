/// <summary>Daten des Ergebnisfensters ohne VCL und Open Tools API: Fundstellen, Symbole und Hierarchien.</summary>
/// <remarks>
/// Daten des Ergebnisfensters (#400), ohne VCL und Open Tools API:
/// Fundstellen (Referenzen, Implementierungen, Umbenennen-Vorschau) mit
/// Zeilentext, nach Datei gruppiert; Symbole der projektweiten Suche
/// (workspace/symbol) und Einträge der Typ- und Aufrufhierarchie. Positionen
/// sind 0-basiert in UTF-16-Einheiten wie im LSP. Fundstellen der Referenzsuche
/// tragen ihre Treffersicherheit (#1119); die Umbenennen-Vorschau nennt nicht
/// geänderte, erschlossene Stellen als erschlossene Einträge. Issues zu einer
/// Methode (#1275) stehen mit ihren Commits als fertige Texte darin.
/// </remarks>
unit Atlas.Plugin.Results.Model;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.WorkspaceEdits;

type
  TAtlasResultEntry = record
    FileName: string;
    /// <summary>0-basiert.</summary>
    Line: Integer;
    /// <summary>0-basiert.</summary>
    Character: Integer;
    /// <summary>Zeilentext ohne Einrückung.</summary>
    Text: string;
    /// <summary>Umbenennen-Vorschau: die Zeile nach der Änderung; sonst leer.</summary>
    Detail: string;
    /// <summary>Sicher oder erschlossen (#1119); Einträge ohne Referenzsuche sind sicher.</summary>
    Confidence: TAtlasConfidence;
    /// <summary>Art des Zugriffs (#2994); None ohne Angabe des Servers oder mit references.access aus.</summary>
    Access: TAtlasAccess;
    /// <summary>Fundstelle in AFileName an Zeile ALine und Zeichen ACharacter, sicher und ohne Text.</summary>
    class function Create(const AFileName: string; ALine, ACharacter: Integer): TAtlasResultEntry; static;
  end;

  TAtlasResultGroup = record
    FileName: string;
    Entries: TArray<TAtlasResultEntry>;
    /// <summary>"Unit1.pas (3)".</summary>
    function Caption: string;
  end;

  /// <summary>Commit unter einem Issue (#1275).</summary>
  TAtlasResultCommit = record
    /// <summary>Kennung für OnIssueCommit (Index beim Aufrufer).</summary>
    Id: Integer;
    Text: string;
  end;

  /// <summary>Issue mit den Commits, die eine Methode bzw. Unit geändert haben (#1275).</summary>
  TAtlasResultIssue = record
    /// <summary>Kennung für OnIssueOpen und SetIssueText (Index beim Aufrufer).</summary>
    Id: Integer;
    Text: string;
    Commits: TArray<TAtlasResultCommit>;
  end;

  /// <summary>Liefert den Text einer Datei (offener Puffer oder Platte); '' wenn sie fehlt.</summary>
  TAtlasReadText = reference to function(const AFileName: string): string;

  /// <summary>Liegen im Lsp-Feature (Atlas.Plugin.Lsp.Contract); Aliase für bestehende Nutzer.</summary>
  TAtlasSymbol = Atlas.Plugin.Lsp.Contract.TAtlasSymbol;
  TAtlasHierarchyDirection = Atlas.Plugin.Lsp.Contract.TAtlasHierarchyDirection;
  TAtlasHierarchyItem = Atlas.Plugin.Lsp.Contract.TAtlasHierarchyItem;
  TAtlasConfidence = Atlas.Plugin.Lsp.Contract.TAtlasConfidence;
  TAtlasAccess = Atlas.Plugin.Lsp.Contract.TAtlasAccess;

{$SCOPEDENUMS ON}
  /// <summary>Umschalter der Verwendungen (#2994): Lesen, Schreiben (auch Adresse und var/out-Übergabe),
  /// Aufrufe.</summary>
  TAtlasAccessGroup = (Read, Write, Call);
{$SCOPEDENUMS OFF}
  TAtlasAccessGroups = set of TAtlasAccessGroup;

  TAtlasResults = class
  public
    /// <summary>Nach Datei gruppiert (Groß-/Kleinschreibung egal), Dateien nach Name, darin nach Position.</summary>
    class function Group(const AEntries: TArray<TAtlasResultEntry>): TArray<TAtlasResultGroup>; static;
    /// <summary>Setzt Text jedes Eintrags aus seiner Zeile; liest jede Datei nur einmal.</summary>
    class procedure FillText(var AEntries: TArray<TAtlasResultEntry>; const AReadText: TAtlasReadText); static;
    /// <summary>Zeilen eines Textes (CRLF, LF oder CR).</summary>
    class function Lines(const AText: string): TArray<string>; static;
    /// <summary>
    /// Fundstellen einer Umbenennung mit Vorschau: je geänderte Zeile ein Eintrag, Text vorher,
    /// Detail nachher. Änderungen über mehrere Zeilen zeigen nur ihren neuen Text. Dateioperationen
    /// (#721) stehen vorn mit Zeile 0: Text = alter Dateiname (leer beim Anlegen), Detail = neuer
    /// (leer beim Löschen).
    /// </summary>
    class function RenamePreview(const AEdit: TLspWorkspaceEdit; const AReadText: TAtlasReadText):
      TArray<TAtlasResultEntry>; static;
    /// <summary>Nur die sicheren Fundstellen (#1119).</summary>
    class function SureOnly(const AEntries: TArray<TAtlasResultEntry>): TArray<TAtlasResultEntry>; static;
    /// <summary>Anzahl der erschlossenen Fundstellen (#1119).</summary>
    class function InferredCount(const AEntries: TArray<TAtlasResultEntry>): Integer; static;
    /// <summary>Umschalter zu AAccess (#2994); False für Typverweis, unbekannt und ohne Angabe: Diese Stellen
    /// bleiben bei jedem Filter sichtbar.</summary>
    class function AccessGroup(AAccess: TAtlasAccess; out AGroup: TAtlasAccessGroup): Boolean; static;
    /// <summary>Trägt ein Eintrag eine Zugriffsart (#2994)?</summary>
    class function HasAccess(const AEntries: TArray<TAtlasResultEntry>): Boolean; static;
    /// <summary>Einträge ohne die abgewählten Umschalter (#2994); Stellen ohne Umschalter bleiben.</summary>
    class function OfAccess(const AEntries: TArray<TAtlasResultEntry>; AShown: TAtlasAccessGroups):
      TArray<TAtlasResultEntry>; static;
    /// <summary>Zahl der Einträge zu AGroup (#2994).</summary>
    class function AccessCount(const AEntries: TArray<TAtlasResultEntry>; AGroup: TAtlasAccessGroup): Integer;
      static;
    /// <summary>Kürzel wie im Vervollständigungs-Popup (fn, pr, fd, ty, …) zu einem LSP SymbolKind.</summary>
    class function SymbolBadge(AKind: Integer): string; static;
    /// <summary>Richtung für die Anfrage zum Vorbereiten: Aufrufe oder Typen.</summary>
    class function IsCallHierarchy(ADirection: TAtlasHierarchyDirection): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.PathKeys;

{ TAtlasResultEntry }

class function TAtlasResultEntry.Create(const AFileName: string; ALine, ACharacter: Integer): TAtlasResultEntry;
begin
  Result := Default(TAtlasResultEntry);
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Character := ACharacter;
end;

{ TAtlasResultGroup }

function TAtlasResultGroup.Caption: string;
begin
  Result := Format('%s (%d)', [ExtractFileName(FileName), Length(Entries)]);
end;

{ TAtlasResults }

class function TAtlasResults.Group(const AEntries: TArray<TAtlasResultEntry>): TArray<TAtlasResultGroup>;
var
  mGroups: TList<TAtlasResultGroup>;
  mIndex: TDictionary<string, Integer>;
  mEntry: TAtlasResultEntry;
  mPosition: Integer;
  mBucket: TAtlasResultGroup;
  mItem: Integer;
  mEntries: TArray<TAtlasResultEntry>;
  // Treffer je Gruppe: Das Anhängen an das Array der Gruppe im Record kopierte es je Treffer (quadratisch in den
  // Treffern einer Datei, im Hauptthread).
  mLists: TObjectList<TList<TAtlasResultEntry>>;
begin
  mGroups := TList<TAtlasResultGroup>.Create;
  mIndex := TDictionary<string, Integer>.Create;
  mLists := TObjectList<TList<TAtlasResultEntry>>.Create;
  try
    for mEntry in AEntries do
    begin
      if not mIndex.TryGetValue(TPathKeys.KeyOf(mEntry.FileName), mPosition) then
      begin
        mBucket := Default(TAtlasResultGroup);
        mBucket.FileName := mEntry.FileName;
        mPosition := mGroups.Add(mBucket);
        mLists.Add(TList<TAtlasResultEntry>.Create);
        mIndex.Add(TPathKeys.KeyOf(mEntry.FileName), mPosition);
      end;
      mLists[mPosition].Add(mEntry);
    end;
    for mItem := 0 to mGroups.Count - 1 do
    begin
      mBucket := mGroups[mItem];
      mEntries := mLists[mItem].ToArray;
      TArray.Sort<TAtlasResultEntry>(mEntries, TComparer<TAtlasResultEntry>.Construct(
        function(const A, B: TAtlasResultEntry): Integer
        begin
          Result := A.Line - B.Line;
          if Result = 0 then
          begin
            Result := A.Character - B.Character;
          end;
        end));
      mBucket.Entries := mEntries;
      mGroups[mItem] := mBucket;
    end;
    mGroups.Sort(TComparer<TAtlasResultGroup>.Construct(
      function(const A, B: TAtlasResultGroup): Integer
      begin
        Result := CompareText(ExtractFileName(A.FileName), ExtractFileName(B.FileName));
        if Result = 0 then
        begin
          Result := CompareText(A.FileName, B.FileName);
        end;
      end));
    Result := mGroups.ToArray;
  finally
    mLists.Free;
    mIndex.Free;
    mGroups.Free;
  end;
end;

class procedure TAtlasResults.FillText(var AEntries: TArray<TAtlasResultEntry>; const AReadText: TAtlasReadText);
var
  mCache: TDictionary<string, TArray<string>>;
  mIndex: Integer;
  mFileLines: TArray<string>;
begin
  mCache := TDictionary<string, TArray<string>>.Create;
  try
    for mIndex := 0 to High(AEntries) do
    begin
      if not mCache.TryGetValue(TPathKeys.KeyOf(AEntries[mIndex].FileName), mFileLines) then
      begin
        mFileLines := Lines(AReadText(AEntries[mIndex].FileName));
        mCache.Add(TPathKeys.KeyOf(AEntries[mIndex].FileName), mFileLines);
      end;
      if (AEntries[mIndex].Line >= 0) and (AEntries[mIndex].Line < Length(mFileLines)) then
      begin
        AEntries[mIndex].Text := Trim(mFileLines[AEntries[mIndex].Line]);
      end;
    end;
  finally
    mCache.Free;
  end;
end;

class function TAtlasResults.Lines(const AText: string): TArray<string>;
begin
  Result := AText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
end;

/// <summary>Einträge für angelegte, umbenannte und gelöschte Dateien.</summary>
function OperationEntries(const AEdit: TLspWorkspaceEdit): TArray<TAtlasResultEntry>;
var
  mOperation: TLspFileOperation;
  mEntry: TAtlasResultEntry;
begin
  Result := nil;
  for mOperation in AEdit.Operations do
  begin
    mEntry := TAtlasResultEntry.Create(mOperation.FileName, 0, 0);
    case mOperation.Kind of
      TLspFileOperationKind.Create:
        mEntry.Detail := ExtractFileName(mOperation.FileName);
      TLspFileOperationKind.Rename:
        begin
          mEntry.Text := ExtractFileName(mOperation.FileName);
          mEntry.Detail := ExtractFileName(mOperation.NewFileName);
        end;
    else
      mEntry.Text := ExtractFileName(mOperation.FileName);
    end;
    Result := Result + [mEntry];
  end;
end;

/// <summary>Zeilen mit Änderungen, aufsteigend, jede einmal.</summary>
function ChangedLines(const AFileEdits: TLspFileEdits): TArray<Integer>;
var
  mChanged: TList<Integer>;
  mKnown: THashSet<Integer>;
  mEdit: TLspTextEdit;
begin
  mChanged := TList<Integer>.Create;
  mKnown := THashSet<Integer>.Create;
  try
    for mEdit in AFileEdits.Edits do
    begin
      if mKnown.Add(mEdit.StartPos.Line) then
      begin
        mChanged.Add(mEdit.StartPos.Line);
      end;
    end;
    mChanged.Sort;
    Result := mChanged.ToArray;
  finally
    mKnown.Free;
    mChanged.Free;
  end;
end;

/// <summary>Zeile nach den Änderungen AOnLine, die in ALine beginnen. Nur Änderungen innerhalb der Zeile lassen
/// sich als Zeile zeigen; sonst der neue Text der übergreifenden Änderung.</summary>
function AfterText(const ABefore: string; const AOnLine: TArray<TLspTextEdit>; ALine: Integer): string;
var
  mEdit, mShifted: TLspTextEdit;
  mSameLine: TArray<TLspTextEdit>;
  mSpanning: Boolean;
begin
  Result := '';
  mSameLine := nil;
  mSpanning := False;
  for mEdit in AOnLine do
  begin
    if mEdit.EndPos.Line <> ALine then
    begin
      // Auch leer: Die Änderung löscht ganze Zeilen.
      Result := mEdit.NewText;
      mSpanning := True;
    end
    else
    begin
      // Auf die eine Zeile bezogen: Zeile 0 in ABefore.
      mShifted := mEdit;
      mShifted.StartPos.Line := 0;
      mShifted.EndPos.Line := 0;
      mSameLine := mSameLine + [mShifted];
    end;
  end;
  if not mSpanning then
    try
      Result := TLspEdits.Apply(ABefore, mSameLine);
    except
      on ELspEditError do
        Result := ABefore;
    end;
end;

/// <summary>Eintrag für eine geänderte Zeile: Text vorher, Detail nachher.</summary>
function LineEntry(const AFileEdits: TLspFileEdits; const AFileLines: TArray<string>;
  ALine: Integer): TAtlasResultEntry;
var
  mBefore: string;
  mOnLine: TArray<TLspTextEdit>;
  mEdit: TLspTextEdit;
begin
  mBefore := '';
  if (ALine >= 0) and (ALine < Length(AFileLines)) then
  begin
    mBefore := AFileLines[ALine];
  end;
  mOnLine := nil;
  for mEdit in AFileEdits.Edits do
  begin
    if mEdit.StartPos.Line = ALine then
    begin
      mOnLine := mOnLine + [mEdit];
    end;
  end;
  Result := TAtlasResultEntry.Create(AFileEdits.FileName, ALine, mOnLine[0].StartPos.Character);
  for mEdit in mOnLine do
  begin
    if mEdit.StartPos.Character < Result.Character then
    begin
      Result.Character := mEdit.StartPos.Character;
    end;
  end;
  Result.Text := Trim(mBefore);
  Result.Detail := Trim(AfterText(mBefore, mOnLine, ALine));
end;

/// <summary>Nicht geänderte, erschlossene Stellen (#1119): zum Prüfen, ohne Vorschau.</summary>
function UnchangedEntries(const AEdit: TLspWorkspaceEdit): TArray<TAtlasResultEntry>;
var
  mPlace: TLspUnchangedPlace;
  mEntry: TAtlasResultEntry;
begin
  Result := nil;
  for mPlace in AEdit.Unchanged do
  begin
    mEntry := TAtlasResultEntry.Create(mPlace.FileName, mPlace.Line, mPlace.Character);
    mEntry.Confidence := mPlace.Confidence;
    Result := Result + [mEntry];
  end;
end;
class function TAtlasResults.RenamePreview(const AEdit: TLspWorkspaceEdit; const AReadText: TAtlasReadText):
  TArray<TAtlasResultEntry>;
var
  mFileEdits: TLspFileEdits;
  mFileLines: TArray<string>;
  mLine: Integer;
  mUnchanged: TArray<TAtlasResultEntry>;
begin
  Result := OperationEntries(AEdit);
  for mFileEdits in AEdit.Files do
  begin
    mFileLines := TAtlasResults.Lines(AReadText(mFileEdits.FileName));
    for mLine in ChangedLines(mFileEdits) do
    begin
      Result := Result + [LineEntry(mFileEdits, mFileLines, mLine)];
    end;
  end;
  mUnchanged := UnchangedEntries(AEdit);
  FillText(mUnchanged, AReadText);
  Result := Result + mUnchanged;
end;

class function TAtlasResults.SureOnly(const AEntries: TArray<TAtlasResultEntry>): TArray<TAtlasResultEntry>;
var
  mEntry: TAtlasResultEntry;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    if not mEntry.Confidence.Inferred then
    begin
      Result := Result + [mEntry];
    end;
  end;
end;

class function TAtlasResults.InferredCount(const AEntries: TArray<TAtlasResultEntry>): Integer;
var
  mEntry: TAtlasResultEntry;
begin
  Result := 0;
  for mEntry in AEntries do
  begin
    if mEntry.Confidence.Inferred then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasResults.AccessGroup(AAccess: TAtlasAccess; out AGroup: TAtlasAccessGroup): Boolean;
begin
  Result := True;
  AGroup := TAtlasAccessGroup.Read;
  case AAccess of
    TAtlasAccess.Read:
      AGroup := TAtlasAccessGroup.Read;
    TAtlasAccess.Write, TAtlasAccess.Address:
      AGroup := TAtlasAccessGroup.Write;
    TAtlasAccess.Call:
      AGroup := TAtlasAccessGroup.Call;
  else
    Result := False;
  end;
end;

class function TAtlasResults.HasAccess(const AEntries: TArray<TAtlasResultEntry>): Boolean;
var
  mEntry: TAtlasResultEntry;
begin
  Result := False;
  for mEntry in AEntries do
  begin
    if mEntry.Access <> TAtlasAccess.None then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

class function TAtlasResults.OfAccess(const AEntries: TArray<TAtlasResultEntry>; AShown: TAtlasAccessGroups):
  TArray<TAtlasResultEntry>;
var
  mEntry: TAtlasResultEntry;
  mGroup: TAtlasAccessGroup;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    if (not AccessGroup(mEntry.Access, mGroup)) or (mGroup in AShown) then
    begin
      Result := Result + [mEntry];
    end;
  end;
end;

class function TAtlasResults.AccessCount(const AEntries: TArray<TAtlasResultEntry>; AGroup: TAtlasAccessGroup):
  Integer;
var
  mEntry: TAtlasResultEntry;
  mGroup: TAtlasAccessGroup;
begin
  Result := 0;
  for mEntry in AEntries do
  begin
    if AccessGroup(mEntry.Access, mGroup) and (mGroup = AGroup) then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasResults.SymbolBadge(AKind: Integer): string;
const
  // Kürzel je SymbolKind nach LSP 3.17: File, Module, Namespace, Package, Class, Method, Property, Field,
  // Constructor, Enum, Interface, Function, Variable, Constant, String, Number, Boolean, Array, Object, Key, Null,
  // EnumMember, Struct, Event, Operator, TypeParameter.
  cBadges: array[1..26] of string = ('un', 'un', 'un', 'un', 'ty', 'fn', 'pr', 'fd', 'fn', 'ty', 'ty', 'fn', 'va',
    'co', 'kw', 'kw', 'kw', 'kw', 'kw', 'kw', 'kw', 'co', 'ty', 'ev', 'kw', 'ty');
  cOther = 'kw';
begin
  Result := cOther;
  if (AKind >= Low(cBadges)) and (AKind <= High(cBadges)) then
  begin
    Result := cBadges[AKind];
  end;
end;

class function TAtlasResults.IsCallHierarchy(ADirection: TAtlasHierarchyDirection): Boolean;
begin
  Result := ADirection in [TAtlasHierarchyDirection.Incoming, TAtlasHierarchyDirection.Outgoing];
end;

end.
