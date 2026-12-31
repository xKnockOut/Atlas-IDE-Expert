/// <summary>Anmeldung der Bereiche der Atlas-Willkommensseite und Benachrichtigung ihrer Beobachter.</summary>
/// <remarks>
/// Bereiche der Atlas-Willkommensseite (#753), ohne VCL und Open Tools API.
/// Jeder Bereich (Zustandskachel #754, Weiterarbeiten #755, Projekte #592 …)
/// meldet sich mit Kennung, Titel, Reihenfolge, Vorgabespalte und der Abfrage
/// seines Einstellungsschalters an. Die IDE-Schicht zeigt nur Bereiche, deren
/// Schalter an ist; ein Bereich mit ausgeschaltetem Schalter wird nicht
/// registriert. Ändert sich der Inhalt eines Bereichs oder die Auswahl,
/// benachrichtigt TAtlasWelcomeSectionList ihre Beobachter (aus jedem Thread; die
/// Beobachter wechseln selbst in den Hauptthread).</remarks>
unit Atlas.IDE.Welcome.Page.Providers.Sections;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.Listeners,
  Atlas.Plugin.Notifications.OrderedItems,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Sections;

type
  /// <summary>Bereiche nach Order und Kennung.</summary>
  TAtlasWelcomeSectionItems = class(TAtlasOrderedItems<TAtlasWelcomeSection>)
  protected
    function IdOf(const AItem: TAtlasWelcomeSection): string; override;
    function OrderOf(const AItem: TAtlasWelcomeSection): Integer; override;
  end;

  TAtlasWelcomeSectionList = class(TInterfacedObject, IAtlasWelcomeSections)
  private
    FItems: TAtlasWelcomeSectionItems;
    FListeners: TAtlasListeners<string>;
  public
    /// <summary>Leere Liste der Bereiche und Beobachter.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Add(const ASection: TAtlasWelcomeSection);
    /// <inheritdoc/>
    procedure Remove(const AId: string);
    /// <inheritdoc/>
    function Find(const AId: string; out ASection: TAtlasWelcomeSection): Boolean;
    /// <inheritdoc/>
    function All: TArray<TAtlasWelcomeSection>;
    /// <inheritdoc/>
    function Visible: TArray<TAtlasWelcomeSection>;
    /// <inheritdoc/>
    function VisibleIds: TArray<string>;
    /// <inheritdoc/>
    procedure Changed(const AId: string); overload;
    /// <inheritdoc/>
    procedure Changed; overload;
    /// <inheritdoc/>
    function Version: Integer;
    /// <inheritdoc/>
    function AddListener(const AListener: TProc<string>): Integer;
    /// <inheritdoc/>
    procedure RemoveListener(AHandle: Integer);
  end;

implementation

{ TAtlasWelcomeSectionItems }

function TAtlasWelcomeSectionItems.IdOf(const AItem: TAtlasWelcomeSection): string;
begin
  Result := AItem.Id;
end;

function TAtlasWelcomeSectionItems.OrderOf(const AItem: TAtlasWelcomeSection): Integer;
begin
  Result := AItem.Order;
end;

{ TAtlasWelcomeSectionList }

constructor TAtlasWelcomeSectionList.Create;
begin
  inherited Create;
  FItems := TAtlasWelcomeSectionItems.Create;
  FListeners := TAtlasListeners<string>.Create;
end;

destructor TAtlasWelcomeSectionList.Destroy;
begin
  FListeners.Free;
  FItems.Free;
  inherited;
end;

procedure TAtlasWelcomeSectionList.Add(const ASection: TAtlasWelcomeSection);
begin
  if ASection.Id = '' then
  begin
    Exit;
  end;
  FItems.Put(ASection);
  FListeners.Changed('');
end;

procedure TAtlasWelcomeSectionList.Remove(const AId: string);
begin
  if FItems.Remove(AId) then
  begin
    FListeners.Changed('');
  end;
end;

function TAtlasWelcomeSectionList.Find(const AId: string; out ASection: TAtlasWelcomeSection): Boolean;
begin
  Result := FItems.Find(AId, ASection);
end;

function TAtlasWelcomeSectionList.All: TArray<TAtlasWelcomeSection>;
begin
  Result := FItems.ToArray;
end;

function TAtlasWelcomeSectionList.Visible: TArray<TAtlasWelcomeSection>;
var
  mSection: TAtlasWelcomeSection;
begin
  Result := nil;
  // Schalter außerhalb der Sperre abfragen: Sie lesen Einstellungen.
  for mSection in All do
  begin
    if mSection.IsEnabled then
    begin
      Result := Result + [mSection];
    end;
  end;
end;

function TAtlasWelcomeSectionList.VisibleIds: TArray<string>;
var
  mSection: TAtlasWelcomeSection;
begin
  Result := nil;
  for mSection in Visible do
  begin
    Result := Result + [mSection.Id];
  end;
end;

procedure TAtlasWelcomeSectionList.Changed(const AId: string);
begin
  FListeners.Changed(AId);
end;

procedure TAtlasWelcomeSectionList.Changed;
begin
  FListeners.Changed('');
end;

function TAtlasWelcomeSectionList.Version: Integer;
begin
  Result := FListeners.Version;
end;

function TAtlasWelcomeSectionList.AddListener(const AListener: TProc<string>): Integer;
begin
  Result := FListeners.Add(AListener);
end;

procedure TAtlasWelcomeSectionList.RemoveListener(AHandle: Integer);
begin
  FListeners.Remove(AHandle);
end;

end.
