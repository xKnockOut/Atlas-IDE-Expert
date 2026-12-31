/// <summary>Zeilen aus den Plänen im Seitenfenster „Gliederung“: Ordnung „Aufrufe“, geerbte und geänderte
/// Mitglieder.</summary>
/// <remarks>
/// Zeilen aus den Plänen im Seitenfenster „Gliederung“ (#3096): Ordnung
/// „Aufrufe“ (#2580), geerbte Mitglieder (#2581) und Änderungen gegenüber der
/// Vergleichsbasis (#2576). Den Vergleichsstand holt sich die Gliederung mit
/// neuen Knoten (TakeChanges, danach SetNodes) und im Takt dazwischen
/// (FollowChanges): Ändern sich nur Punkte, bleiben die Zeilen samt Auswahl
/// stehen; während ein Mitglied gezogen wird, ändert sich nichts.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.Frame.Plans;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Editor.Outline.Contract.Calls,
  Atlas.IDE.Editor.Outline.Contract.Changes,
  Atlas.IDE.Editor.Outline.Contract.Ancestors,
  Atlas.IDE.Editor.Outline.Contract.Plans,
  Atlas.IDE.Editor.Outline.Hosting.ChangeFollower,
  Atlas.IDE.Editor.Outline.Hosting.ExtraRows,
  Atlas.IDE.Editor.Outline.Hosting.Frame.Rows;

type
  /// <summary>Zeilen aus den Plänen: Ordnung „Aufrufe“ (#2580), geerbte Mitglieder (#2581) und Änderungen
  /// (#2576).</summary>
  TAtlasOutlineFramePlans = class(TAtlasOutlineFrameRows)
  private
    FPlans: IAtlasOutlinePlans;
    /// <summary>Aufrufe je Methode für die Ordnung „Aufrufe“ (#2580).</summary>
    FCalls: TAtlasOutlineCalls;
    FInherited: TAtlasOutlineInheritedSet;
    FShowInherited: Boolean;
    FOnOpenLocation: TProc<string, Integer, Integer>;
    FOnOverride: TProc<TAtlasOutlineExtraRow>;
    FOnInheritedChanged: TProc<Boolean>;
    /// <summary>Vergleichsstand der gezeigten Datei (#2576).</summary>
    FFollower: TAtlasOutlineChangeFollower;
    /// <summary>Änderungen zu FNodes aus FFollower.</summary>
    FChangeSet: TAtlasOutlineChangeSet;
    /// <summary>Punkte erwünscht (outline.changeMarks)?</summary>
    FShowChanges: Boolean;
    /// <summary>„Nur geänderte“ gewählt; gilt nur mit Vergleichsstand.</summary>
    FOnlyChanged: Boolean;
    /// <summary>Vergleich aus ASource übernehmen, ohne ShowChanges keinen; True, wenn er sich geändert hat.</summary>
    function UpdateFollower(const ASource: IAtlasLineChangesLookup; const AFileName, AText: string): Boolean;
    /// <summary>FChangeSet, Filter und Menüeintrag zu FNodes und FFollower; füllt die Liste nicht.</summary>
    procedure ApplyChanges;
    /// <summary>Geerbte Mitglieder zeigen? Setzt den Menüeintrag und füllt die Liste neu.</summary>
    procedure SetShowInherited(AValue: Boolean);
  protected
    procedure NodesChanged; override;
    /// <summary>Müssen die Zeilen gerade stehen bleiben?</summary>
    function HoldsRows: Boolean; virtual;
    function ExtendRows(const ARows: TArray<TAtlasOutlineRow>): TArray<TAtlasOutlineRow>; override;
    /// <summary>Beschreibung der gewählten Zeile, wenn sie geerbt ist.</summary>
    function SelectedExtra(out AExtra: TAtlasOutlineExtraRow): Boolean;
    /// <summary>„Überschreiben“ nur an abstrakten, nicht überschriebenen Mitgliedern.</summary>
    procedure UpdateOverrideItem;
    /// <summary>Menüeintrag „Geerbte Mitglieder“: umschalten und melden.</summary>
    procedure InheritedItemClick(Sender: TObject);
    /// <summary>Menüeintrag „Überschreiben“: die gewählte geerbte Methode melden.</summary>
    procedure OverrideItemClick(Sender: TObject);
    /// <summary>Menüeintrag „Nur geänderte“: umschalten.</summary>
    procedure OnlyChangedItemClick(Sender: TObject);
  public
    /// <summary>Vergleichsstand der Datei AFileName mit dem Text AText übernehmen, ohne neu zu zeichnen: vor SetNodes
    /// bzw. SetMessage. ASource nil (kein Modul Versionsverwaltung): keine Punkte.</summary>
    procedure TakeChanges(const ASource: IAtlasLineChangesLookup; const AFileName, AText: string);
    /// <summary>Takt ohne neue Knoten: ein neuer Vergleichsstand setzt die Punkte und, wenn andere Zeilen zu sehen
    /// sind, die Liste neu. True dann: Den Eintrag am Cursor muss der Aufrufer neu wählen (HighlightAt).</summary>
    function FollowChanges(const ASource: IAtlasLineChangesLookup; const AFileName, AText: string): Boolean;
    /// <summary>Aufrufe je Methode (atlas.server.unitCalls) für die Ordnung „Aufrufe“; zeichnet neu.</summary>
    procedure SetCalls(const ACalls: TAtlasOutlineCalls);
    /// <summary>Geerbte Mitglieder je Typ (atlas.server.inheritedMembers); zeichnet neu.</summary>
    procedure SetInherited(const AInherited: TAtlasOutlineInheritedSet);
    /// <summary>Gewählte Zeile ist geerbt: ihre Deklaration im Vorfahr öffnen (OnOpenLocation). False sonst.
    /// </summary>
    function OpenExtra: Boolean;
    /// <summary>Rechnungen der Gliederung; gleich nach dem Anlegen setzen, vor Knoten und Schaltern.</summary>
    property Plans: IAtlasOutlinePlans read FPlans write FPlans;
    /// <summary>Geerbte Mitglieder unter den Typen zeigen (#2581).</summary>
    property ShowInherited: Boolean read FShowInherited write SetShowInherited;
    /// <summary>Punkte vor geänderten Einträgen zeigen (outline.changeMarks, #2576); gilt ab dem nächsten Takt.
    /// </summary>
    property ShowChanges: Boolean read FShowChanges write FShowChanges;
    /// <summary>Datei, Zeile und Zeichen (0-basiert) einer geerbten Deklaration öffnen.</summary>
    property OnOpenLocation: TProc<string, Integer, Integer> read FOnOpenLocation write FOnOpenLocation;
    /// <summary>„Überschreiben“ an einem abstrakten Mitglied; ohne Zuweisung fehlt der Eintrag.</summary>
    property OnOverride: TProc<TAtlasOutlineExtraRow> read FOnOverride write FOnOverride;
    /// <summary>„Geerbte zeigen“ im Menü umgeschaltet.</summary>
    property OnInheritedChanged: TProc<Boolean> read FOnInheritedChanged write FOnInheritedChanged;
  end;

implementation

uses
  Atlas.IDE.Editor.Outline.Hosting.CallRows,
  Atlas.IDE.Editor.Outline.Hosting.ChangeRows,
  Atlas.IDE.Editor.Outline.Hosting.InheritedRows;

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
    Result := TAtlasOutlineCallRows.Build(FPlans.Calls, FNodes, Result, FCalls);
  end;
  // Mit Suchtext und „Nur geänderte“ nur die eigenen Treffer.
  if FShowInherited and not FFilter.Narrows then
  begin
    Result := TAtlasOutlineInheritedRows.Build(FNodes, Result, FPlans.Inheritance.TypesOf(FNodes), FInherited,
      FExtras);
  end;
  // „Zeilen gelöscht“ ist kein Treffer der Suche.
  if FFilter.Text = '' then
  begin
    Result := TAtlasOutlineChangeRows.Build(Result, FChangeSet, FExtras);
  end
  else
  begin
    TAtlasOutlineChangeRows.Mark(Result, FChangeSet);
  end;
end;

procedure TAtlasOutlineFramePlans.ApplyChanges;
var
  mFiltered: Boolean;
begin
  mFiltered := FFilter.Only <> nil;
  FChangeSet := FPlans.Changes.Build(FNodes, FFollower.Changes);
  FFilter.Only := nil;
  if FOnlyChanged and FFollower.Known then
  begin
    FFilter.Only := FChangeSet.Own;
  end;
  FOnlyChangedItem.Visible := FFollower.Known;
  FOnlyChangedItem.Checked := FOnlyChanged;
  if mFiltered <> (FFilter.Only <> nil) then
  begin
    UpdateButtons;
  end;
end;

procedure TAtlasOutlineFramePlans.NodesChanged;
begin
  inherited NodesChanged;
  ApplyChanges;
end;

function TAtlasOutlineFramePlans.HoldsRows: Boolean;
begin
  Result := False;
end;

function TAtlasOutlineFramePlans.UpdateFollower(const ASource: IAtlasLineChangesLookup; const AFileName,
  AText: string): Boolean;
begin
  if FShowChanges then
  begin
    Result := FFollower.Follow(FPlans.Changes, ASource, AFileName, AText);
  end
  else
  begin
    Result := FFollower.Follow(FPlans.Changes, nil, AFileName, AText);
  end;
end;

procedure TAtlasOutlineFramePlans.TakeChanges(const ASource: IAtlasLineChangesLookup; const AFileName, AText: string);
begin
  UpdateFollower(ASource, AFileName, AText);
end;

function TAtlasOutlineFramePlans.FollowChanges(const ASource: IAtlasLineChangesLookup; const AFileName,
  AText: string): Boolean;
var
  mBefore: TAtlasOutlineChangeSet;
  mFiltered: Boolean;
begin
  Result := False;
  if HoldsRows or not UpdateFollower(ASource, AFileName, AText) then
  begin
    Exit;
  end;
  mBefore := FChangeSet;
  mFiltered := FFilter.Only <> nil;
  ApplyChanges;
  if (mFiltered = (FFilter.Only <> nil)) and TAtlasOutlineChangeRows.SameRows(mBefore, FChangeSet, mFiltered) then
  begin
    TAtlasOutlineChangeRows.Mark(FRows, FChangeSet);
    FList.Invalidate;
  end
  else
  begin
    Refill;
    Result := True;
  end;
end;

procedure TAtlasOutlineFramePlans.OnlyChangedItemClick(Sender: TObject);
begin
  FOnlyChanged := not FOnlyChanged;
  ApplyChanges;
  Refill;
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
