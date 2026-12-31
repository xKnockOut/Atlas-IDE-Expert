/// <summary>Vergleichsbasis der Änderungsmarken ohne IDE: Wahl je Projektgruppe merken und den Stand einer Datei
/// lesen.</summary>
/// <remarks>
/// Vergleichsbasis der Änderungsmarken (#898), ohne VCL und Open Tools API:
/// - TAtlasBaseChoices hält die Wahl je Projektgruppe (Schlüssel: Pfad der .groupproj bzw. .dproj, Groß- und
///   Kleinschreibung egal) und schreibt sie als JSON-Objekt {"&lt;Pfad&gt;": "branch:develop"}. Eine Wahl gleich der
///   Einstellung wird nicht gemerkt: Die Gruppe folgt dann wieder der Einstellung.
/// - TAtlasLineStands.Read liest den Stand einer Datei in der gewählten Basis. Gibt es die Basis nicht oder antwortet
///   der Server nicht, gilt der letzte Stand der Arbeitskopie (Fallback). Fehlt nur die Datei in der Basis, ist sie
///   dort neu: leerer Stand, alle Zeilen gelten als hinzugefügt, sofern sie überhaupt versioniert ist.
/// </remarks>
unit Atlas.IDE.VersionControl.LineChanges.Internals.Comparison;

interface

uses
  System.Generics.Collections,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison;

type
  /// <summary>Gewählte Vergleichsbasis je Projektgruppe.</summary>
  TAtlasBaseChoices = class
  private
    FItems: TDictionary<string, string>;
  public
    /// <summary>Leere Ablage ohne gemerkte Wahl.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Übernimmt die Wahl aus dem JSON-Text AText; False, wenn er unbrauchbar ist (dann bleibt nichts
    /// gemerkt).</summary>
    function Load(const AText: string): Boolean;
    /// <summary>Wahl als JSON-Text, Schlüssel sortiert.</summary>
    function ToText: string;
    /// <summary>Basis der Gruppe AKey; ohne eigene Wahl die aus der Einstellung ADefault.</summary>
    function BaseOf(const AKey, ADefault: string): TAtlasVcsBase;
    /// <summary>Merkt ABase für AKey; gleich der Einstellung ADefault vergisst die Wahl.</summary>
    procedure Choose(const AKey, ADefault: string; const ABase: TAtlasVcsBase);
  end;

  /// <summary>Liest den Stand einer Datei in der Vergleichsbasis.</summary>
  TAtlasLineStands = class
  public
    /// <summary>Stand von AFileName in ABase; startet Prozesse, nur im Hintergrund aufrufen.</summary>
    class function Read(const AVcs: IAtlasVersionControl; const AFileName: string; const ABase: TAtlasVcsBase;
      const AMainBranch: string): TAtlasLineStand; static;
    /// <summary>Kurze Kennung des Stands zu ABase ("1a2b3c4", "r42"); '' wenn es ihn nicht gibt oder SVN nur „neuester
    /// Stand“ sagt. Startet Prozesse, nur im Hintergrund aufrufen.</summary>
    class function RevisionOf(const AVcs: IAtlasVersionControl; const ABase: TAtlasVcsBase;
      const AMainBranch: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json;

const
  /// <summary>Stand „neueste Revision im Repository“ unter SVN; welche das ist, weiß nur der Server.</summary>
  cNewest = 'HEAD';

{ TAtlasBaseChoices }

constructor TAtlasBaseChoices.Create;
begin
  inherited Create;
  FItems := TDictionary<string, string>.Create;
end;

destructor TAtlasBaseChoices.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TAtlasBaseChoices.Load(const AText: string): Boolean;
var
  mRoot: TJSONObject;
  mPair: TJSONPair;
begin
  FItems.Clear;
  mRoot := TJsonRead.ParseObject(AText);
  try
    Result := mRoot <> nil;
    if Result then
    begin
      for mPair in mRoot do
      begin
        if TJsonRead.IsString(mPair.JsonValue) then
        begin
          FItems.AddOrSetValue(mPair.JsonString.Value.ToLower, mPair.JsonValue.Value);
        end;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

function TAtlasBaseChoices.ToText: string;
var
  mRoot: TJSONObject;
  mKeys: TArray<string>;
  mKey: string;
begin
  mKeys := FItems.Keys.ToArray;
  TArray.Sort<string>(mKeys);
  mRoot := TJSONObject.Create;
  for mKey in mKeys do
  begin
    TJsonBuild.AddText(mRoot, mKey, FItems[mKey]);
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

function TAtlasBaseChoices.BaseOf(const AKey, ADefault: string): TAtlasVcsBase;
var
  mText: string;
begin
  if not FItems.TryGetValue(AKey.ToLower, mText) then
  begin
    mText := ADefault;
  end;
  Result := TAtlasVcsBase.FromText(mText);
end;

procedure TAtlasBaseChoices.Choose(const AKey, ADefault: string; const ABase: TAtlasVcsBase);
begin
  if ABase.ToText = TAtlasVcsBase.FromText(ADefault).ToText then
  begin
    FItems.Remove(AKey.ToLower);
  end
  else
  begin
    FItems.AddOrSetValue(AKey.ToLower, ABase.ToText);
  end;
end;

{ TAtlasLineStands }

/// <summary>Letzter Stand der Arbeitskopie, wie die Marken ihn schon immer lesen.</summary>
function WorkingCopyStand(const AVcs: IAtlasVersionControl; const AFileName: string): TAtlasLineStand;
begin
  Result := Default(TAtlasLineStand);
  Result.Outcome := AVcs.FileAt(AFileName, '', Result.Content);
end;

class function TAtlasLineStands.Read(const AVcs: IAtlasVersionControl; const AFileName: string;
  const ABase: TAtlasVcsBase; const AMainBranch: string): TAtlasLineStand;
var
  mComparison: IAtlasVcsComparison;
  mStand: TAtlasVcsBaseStand;
  mContent: TBytes;
  mFound: Boolean;
begin
  // Auch als Prüfung, ob die Datei versioniert ist: Eine neue Datei ohne Repository bekommt keine Marken.
  Result := WorkingCopyStand(AVcs, AFileName);
  if (ABase.Kind = TAtlasVcsBaseKind.WorkingCopy) or (Result.Outcome <> TAtlasVcsOutcome.Ok) then
  begin
    Exit;
  end;
  Result.Fallback := not Supports(AVcs, IAtlasVcsComparison, mComparison) or
    (mComparison.ResolveBase(ABase, AMainBranch, mStand) <> TAtlasVcsOutcome.Ok);
  if Result.Fallback then
  begin
    Exit;
  end;
  // Server nicht erreichbar, Anmeldung nötig, Zeitlimit: Über die Basis ist nichts bekannt.
  Result.Fallback := mComparison.ContentAt(AFileName, mStand, mContent, mFound) <> TAtlasVcsOutcome.Ok;
  if not Result.Fallback then
  begin
    // Leer, wenn es die Datei in der Basis noch nicht gab.
    Result.Content := mContent;
  end;
end;

class function TAtlasLineStands.RevisionOf(const AVcs: IAtlasVersionControl; const ABase: TAtlasVcsBase;
  const AMainBranch: string): string;
var
  mComparison: IAtlasVcsComparison;
  mStand: TAtlasVcsBaseStand;
  mHead: TAtlasVcsHead;
  mKnown: Boolean;
begin
  mStand := TAtlasVcsBaseStand.Make('', '');
  mKnown := (ABase.Kind = TAtlasVcsBaseKind.WorkingCopy) or (Supports(AVcs, IAtlasVcsComparison, mComparison) and
    (mComparison.ResolveBase(ABase, AMainBranch, mStand) = TAtlasVcsOutcome.Ok));
  mHead := TAtlasVcsHead.Empty;
  mHead.Revision := mStand.Revision;
  if mKnown and (mStand.Revision = '') then
  begin
    mKnown := AVcs.Head(mHead) = TAtlasVcsOutcome.Ok;
  end;
  Result := '';
  if mKnown and (mHead.Revision <> cNewest) then
  begin
    Result := mHead.ShortRevision(AVcs.Kind);
  end;
end;

end.
