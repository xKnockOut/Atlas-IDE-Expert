/// <summary>Zeilen aus den Plänen im Seitenfenster „Gliederung“: Ordnung „Aufrufe“ und geerbte Mitglieder.</summary>
/// <remarks>
/// Zeilen aus den Plänen im Seitenfenster „Gliederung“ (#3096): Ordnung
/// „Aufrufe“ (#2580) und geerbte Mitglieder (#2581).</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.Frame.Plans;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Hosting.CallPlan,
  Atlas.IDE.Editor.Outline.Hosting.InheritedPlan,
  Atlas.IDE.Editor.Outline.Hosting.Frame.Rows;

type
  /// <summary>Zeilen aus den Plänen: Ordnung „Aufrufe“ (#2580) und geerbte Mitglieder (#2581).</summary>
  TAtlasOutlineFramePlans = class(TAtlasOutlineFrameRows)
  private
    /// <summary>Aufrufe je Methode für die Ordnung „Aufrufe“ (#2580).</summary>
    FCalls: TAtlasOutlineCalls;
    FInherited: TAtlasOutlineInheritedSet;
    FShowInherited: Boolean;
    FOnOpenLocation: TProc<string, Integer, Integer>;
    FOnOverride: TProc<TAtlasOutlineExtraRow>;
    FOnInheritedChanged: TProc<Boolean>;
    /// <summary>Geerbte Mitglieder zeigen? Setzt den Menüeintrag und füllt die Liste neu.</summary>
    procedure SetShowInherited(AValue: Boolean);
  protected
    function ExtendRows(const ARows: TArray<TAtlasOutlineRow>): TArray<TAtlasOutlineRow>; override;
    /// <summary>Beschreibung der gewählten Zeile, wenn sie geerbt ist.</summary>
    function SelectedExtra(out AExtra: TAtlasOutlineExtraRow): Boolean;
    /// <summary>„Überschreiben“ nur an abstrakten, nicht überschriebenen Mitgliedern.</summary>
    procedure UpdateOverrideItem;
    /// <summary>Menüeintrag „Geerbte Mitglieder“: umschalten und melden.</summary>
    procedure InheritedItemClick(Sender: TObject);
    /// <summary>Menüeintrag „Überschreiben“: die gewählte geerbte Methode melden.</summary>
    procedure OverrideItemClick(Sender: TObject);
  public
    /// <summary>Aufrufe je Methode (atlas.server.unitCalls) für die Ordnung „Aufrufe“; zeichnet neu.</summary>
    procedure SetCalls(const ACalls: TAtlasOutlineCalls);
    /// <summary>Geerbte Mitglieder je Typ (atlas.server.inheritedMembers); zeichnet neu.</summary>
    procedure SetInherited(const AInherited: TAtlasOutlineInheritedSet);
    /// <summary>Gewählte Zeile ist geerbt: ihre Deklaration im Vorfahr öffnen (OnOpenLocation). False sonst.
    /// </summary>
    function OpenExtra: Boolean;
    /// <summary>Geerbte Mitglieder unter den Typen zeigen (#2581).</summary>
    property ShowInherited: Boolean read FShowInherited write SetShowInherited;
    /// <summary>Datei, Zeile und Zeichen (0-basiert) einer geerbten Deklaration öffnen.</summary>
    property OnOpenLocation: TProc<string, Integer, Integer> read FOnOpenLocation write FOnOpenLocation;
    /// <summary>„Überschreiben“ an einem abstrakten Mitglied; ohne Zuweisung fehlt der Eintrag.</summary>
    property OnOverride: TProc<TAtlasOutlineExtraRow> read FOnOverride write FOnOverride;
    /// <summary>„Geerbte zeigen“ im Menü umgeschaltet.</summary>
    property OnInheritedChanged: TProc<Boolean> read FOnInheritedChanged write FOnInheritedChanged;
  end;

implementation


procedure TAtlasOutlineFramePlans.SetCalls(const ACalls: TAtlasOutlineCalls);
begin
  FCalls := ACalls;
  if FSort = TAtlasOutlineSort.Calls then
  begin
    Refill;
  end;
end;

procedure TAtlasOutlineFramePlans.SetInherited(const AInherited: TAtlasOutlineInheritedSet);
begin
  FInherited := AInherited;
  if FShowInherited then
  begin
    Refill;
  end;
end;

procedure TAtlasOutlineFramePlans.SetShowInherited(AValue: Boolean);
begin
  FInheritedItem.Checked := AValue;
  if FShowInherited = AValue then
  begin
    Exit;
  end;
  FShowInherited := AValue;
  Refill;
end;

function TAtlasOutlineFramePlans.ExtendRows(const ARows: TArray<TAtlasOutlineRow>): TArray<TAtlasOutlineRow>;
begin
  Result := ARows;
  if FSort = TAtlasOutlineSort.Calls then
  begin
    Result := TAtlasOutlineCallPlan.Rows(FNodes, Result, FCalls);
  end;
  // Mit Suchtext nur die eigenen Treffer.
  if FShowInherited and (FFilter.Text = '') then
  begin
    Result := TAtlasOutlineInheritedPlan.Rows(FNodes, Result, FInherited, FExtras);
  end;
end;

function TAtlasOutlineFramePlans.SelectedExtra(out AExtra: TAtlasOutlineExtraRow): Boolean;
var
  mIndex: Integer;
begin
  AExtra := Default(TAtlasOutlineExtraRow);
  Result := False;
  if not FList.HandleAllocated then
  begin
    Exit;
  end;
  mIndex := FList.ItemIndex;
  Result := (mIndex >= 0) and (mIndex <= High(FRows)) and (FRows[mIndex].Kind = TAtlasOutlineRowKind.Extra);
  if Result then
  begin
    AExtra := FExtras[FRows[mIndex].Extra];
  end;
end;

function TAtlasOutlineFramePlans.OpenExtra: Boolean;
var
  mExtra: TAtlasOutlineExtraRow;
begin
  Result := SelectedExtra(mExtra);
  if Result and (mExtra.FileName <> '') and Assigned(FOnOpenLocation) then
  begin
    FOnOpenLocation(mExtra.FileName, mExtra.Line, mExtra.Character);
  end;
end;

procedure TAtlasOutlineFramePlans.UpdateOverrideItem;
var
  mExtra: TAtlasOutlineExtraRow;
begin
  FOverrideItem.Visible := Assigned(FOnOverride) and SelectedExtra(mExtra) and
    (mExtra.Style = TAtlasOutlineExtraStyle.Open);
end;

procedure TAtlasOutlineFramePlans.InheritedItemClick(Sender: TObject);
begin
  ShowInherited := not FShowInherited;
  if Assigned(FOnInheritedChanged) then
  begin
    FOnInheritedChanged(FShowInherited);
  end;
end;

procedure TAtlasOutlineFramePlans.OverrideItemClick(Sender: TObject);
var
  mExtra: TAtlasOutlineExtraRow;
begin
  if SelectedExtra(mExtra) and Assigned(FOnOverride) then
  begin
    FOnOverride(mExtra);
  end;
end;

end.
