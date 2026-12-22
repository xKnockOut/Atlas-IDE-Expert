unit Atlas.Tests.VcsChangesFake;

// Testhilfe: geänderte Dateien und Zeilen ohne git oder svn. Merkt sich, wie Load gerufen wurde, und liefert die im
// Test gesetzten Dateien, Zeilen und Basistexte; mit ASvn = True verhält sie sich wie SVN (Basis BASE, kein Abzweig).

interface

uses
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.Hotspots.Contract,
  Core.VersionControlChanges;

type
  TVcsChangesFake = class(TVcsChanges)
  private
    FSvn: Boolean;
    FBaseFiles: TArray<string>;
    FBaseTexts: TArray<string>;
  public
    LoadedRef: string;
    LoadedMergeBase: Boolean;
    LoadedDefaultBase: Boolean;
    LoadedUncommitted: Boolean;
    LoadedLines: Boolean;
    BeforeDays: Integer;
    BeforeNow: TDateTime;
    /// <summary>Antwort von BaseIsHead.</summary>
    AtHead: Boolean;
    /// <summary>Änderungen wie von Git (ASvn = False) bzw. SVN.</summary>
    constructor Create(ASvn: Boolean);
    /// <summary>Setzt Wurzel, geänderte Dateien (volle Pfade) und geänderte Zeilen.</summary>
    procedure SetChanges(const ARepoRoot: string; const AFiles: TArray<string>; const ALines: TArray<TChangedLines>);
    /// <summary>Nimmt die Änderung AKind an AFileName (voller Pfad) auf; AOldFileName nur bei Renamed (#2585).
    /// </summary>
    procedure AddFile(AKind: THotspotChangeKind; const AFileName: string; const AOldFileName: string = '');
    /// <summary>Text von AFileName im verglichenen Stand (BaseText).</summary>
    procedure AddBase(const AFileName, AText: string);
    /// <inheritdoc/>
    procedure Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted, AWithLines: Boolean);
      override;
    /// <inheritdoc/>
    function Name: string; override;
    /// <inheritdoc/>
    function HeadRef: string; override;
    /// <inheritdoc/>
    function HasMergeBase: Boolean; override;
    /// <inheritdoc/>
    function BaseIsHead: Boolean; override;
    /// <inheritdoc/>
    function RefBefore(ADays: Integer; ANow: TDateTime): string; override;
    /// <inheritdoc/>
    function BaseText(const AFileName: string; out AText: string): Boolean; override;
  end;

implementation

uses
  System.SysUtils;

constructor TVcsChangesFake.Create(ASvn: Boolean);
begin
  inherited Create(nil, '');
  FSvn := ASvn;
end;

procedure TVcsChangesFake.SetChanges(const ARepoRoot: string; const AFiles: TArray<string>;
  const ALines: TArray<TChangedLines>);
begin
  FRepoRoot := ARepoRoot;
  FFiles := AFiles;
  FLines := ALines;
end;

procedure TVcsChangesFake.AddFile(AKind: THotspotChangeKind; const AFileName, AOldFileName: string);
begin
  FChanges := FChanges + [THotspotFileChange.Make(AFileName, AOldFileName, AKind, -1, -1)];
  if AKind <> THotspotChangeKind.Deleted then
  begin
    FFiles := FFiles + [AFileName];
  end;
end;

procedure TVcsChangesFake.AddBase(const AFileName, AText: string);
begin
  FBaseFiles := FBaseFiles + [AFileName];
  FBaseTexts := FBaseTexts + [AText];
end;

function TVcsChangesFake.BaseText(const AFileName: string; out AText: string): Boolean;
var
  mIndex: Integer;
begin
  AText := '';
  for mIndex := 0 to High(FBaseFiles) do
  begin
    if SameFileName(FBaseFiles[mIndex], AFileName) then
    begin
      AText := FBaseTexts[mIndex];
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TVcsChangesFake.Load(const ARef: string; AMergeBase, ADefaultBase, AIncludeUncommitted,
  AWithLines: Boolean);
begin
  LoadedRef := ARef;
  LoadedMergeBase := AMergeBase;
  LoadedDefaultBase := ADefaultBase;
  LoadedUncommitted := AIncludeUncommitted;
  LoadedLines := AWithLines;
end;

function TVcsChangesFake.Name: string;
begin
  Result := 'Git';
  if FSvn then
  begin
    Result := 'SVN';
  end;
end;

function TVcsChangesFake.HeadRef: string;
begin
  Result := 'HEAD';
  if FSvn then
  begin
    Result := 'BASE';
  end;
end;

function TVcsChangesFake.HasMergeBase: Boolean;
begin
  Result := not FSvn;
end;

function TVcsChangesFake.BaseIsHead: Boolean;
begin
  Result := AtHead;
end;

function TVcsChangesFake.RefBefore(ADays: Integer; ANow: TDateTime): string;
begin
  BeforeDays := ADays;
  BeforeNow := ANow;
  Result := 'vor' + IntToStr(ADays);
end;

end.
