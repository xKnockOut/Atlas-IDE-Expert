/// <summary>Zustandskachel „Atlas“ in der IDE: Quelle des Bereichs und Anmeldung als Bereich atlas.state.</summary>
/// <remarks>
/// Zustandskachel „Atlas“ in der IDE (#754): Quelle des Bereichs
/// (IAtlasStateSource) und Anmeldung als Bereich atlas.state der
/// Willkommensseite (bzw. des Fensters „Atlas-Start“).
/// - Die Zeilen liest die Kachel aus der Registry des Atlas-Statusfelds
///   (#591): Server und Index (TAtlasIdeStatusLines), Version
///   (TAtlasIdeUpdates, #495), Einrichtung (TAtlasIdeSetupChecklist, #625),
///   Diagnosemodus (TAtlasIdeDiagnosticMode, #479). Ein Klick auf eine Zeile
///   führt die Aktion der Statusfeld-Zeile aus.
/// - Knöpfe über TAtlasStateActions aus der Komposition: Server neu starten,
///   Einstellungen (#227), Log-Ordner im Explorer, Jetzt aktualisieren (#495).
/// - Neu gezeichnet wird bei einer Zustandsänderung: Ein Beobachter der
///   Registry vergleicht im Hauptthread den Fingerabdruck der Zeilen und meldet
///   nur echte Änderungen (Bereich neu zeichnen bzw. bei
///   welcomePage.statusTile.onlyProblems ein- oder ausblenden); kein
///   Zeitgeber.
/// - Schalter welcomePage.statusTile; die Kachel liest nur, was schon da ist,
///   und startet keinen Server.</remarks>
unit Atlas.IDE.Welcome.Adapters.State;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Access;

type
  /// <summary>Knöpfe der Kachel; gesetzt von der Komposition. nil = Knopf ohne Wirkung.</summary>
  TAtlasStateActions = record
    Restart: TProc;
    Settings: TProc;
    LogFolder: TProc;
    Update: TProc;
  end;

  TAtlasIdeWelcomeState = class;

  /// <summary>Verbindung von Beobachter, Warteschlange und Bereich zur laufenden Quelle; je Start eine.</summary>
  IAtlasStateLink = interface
    ['{0B7C6A52-3E0F-4E6B-8D3C-5A9E1F7C2D48}']
    /// <summary>Die Quelle; nil nach Cut.</summary>
    function Source: TAtlasIdeWelcomeState;
    /// <summary>Merkt eine Prüfung vor (aus jedem Thread); False, wenn schon eine unterwegs ist.</summary>
    function TryQueue: Boolean;
    /// <summary>Die vorgemerkte Prüfung läuft: Ab jetzt darf die nächste kommen.</summary>
    procedure Dequeued;
    /// <summary>Quelle vergessen (nur im Hauptthread).</summary>
    procedure Cut;
  end;

  TAtlasIdeWelcomeState = class(TInterfacedObject, IAtlasStateSource)
  public const
    /// <summary>Reihenfolge außerhalb des Atlas-Layouts.</summary>
    cOrder = 10;
  private
    // Regeln, Bereiche und Einstellungen; reicht die Shell herein.
    FPage: TAtlasPageAccess;
    FRegistry: IAtlasStatusRegistry;
    FActions: TAtlasStateActions;
    FListener: Integer;
    // Ab Start; der Beobachter und Kopien des Bereichs halten nur sie, nie die Quelle.
    FLink: IAtlasStateLink;
    FStopped: Boolean;
    // Zuletzt gemeldeter Stand: Fingerabdruck der Zeilen und ob die Kachel sichtbar war.
    FSignature: string;
    FShown: Boolean;
    /// <summary>Prüft die Zeilen und meldet die Kachel neu, wenn sie erscheinen oder verschwinden soll.</summary>
    procedure Check;
    /// <summary>Kachel zeigen nach Schalter, „nur bei Problemen“ und den Zeilen ARows?</summary>
    function ShouldShow(const ARows: TAtlasStateRows): Boolean;
  public
    /// <summary>Kachel über den Zeilen von ARegistry mit den Aktionen AActions; APage: Regeln, Bereiche und
    /// Einstellungen.</summary>
    constructor Create(const APage: TAtlasPageAccess; const ARegistry: IAtlasStatusRegistry;
      const AActions: TAtlasStateActions);
    /// <summary>Kachel mit den Zeilen des Statusfelds und den Knöpfen über die Dienste von Base (TAtlasIdeHost,
    /// #1455).</summary>
    class function CreateForHost(const APage: TAtlasPageAccess): TAtlasIdeWelcomeState; static;
    destructor Destroy; override;
    /// <summary>Bereich, Fabrik und Beobachter anmelden.</summary>
    procedure Start;
    /// <summary>Alles abmelden (beim Entladen); danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Anmeldung der Zustandskachel mit Titel, Spalte und Schalter; vor Start und nach Stop zeigt sie nichts.
    /// </summary>
    function Section: TAtlasWelcomeSection;
    { IAtlasStateSource }
    /// <inheritdoc/>
    function Rows: TAtlasStateRows;
    /// <inheritdoc/>
    procedure RunRow(const AId: string);
    /// <inheritdoc/>
    procedure Run(AButton: TAtlasStateButton);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Welcome.Core.Texts,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Foundation.Settings;

type
  TStateLink = class(TInterfacedObject, IAtlasStateLink)
  private
    FSource: TAtlasIdeWelcomeState;
    // 1 = eine Prüfung ist unterwegs (Beobachter melden auch aus Hintergrund-Threads).
    FQueued: Integer;
  public
    constructor Create(ASource: TAtlasIdeWelcomeState);
    /// <inheritdoc/>
    function Source: TAtlasIdeWelcomeState;
    /// <inheritdoc/>
    function TryQueue: Boolean;
    /// <inheritdoc/>
    procedure Dequeued;
    /// <inheritdoc/>
    procedure Cut;
  end;

{ TStateLink }

constructor TStateLink.Create(ASource: TAtlasIdeWelcomeState);
begin
  inherited Create;
  FSource := ASource;
end;

function TStateLink.Source: TAtlasIdeWelcomeState;
begin
  Result := FSource;
end;

function TStateLink.TryQueue: Boolean;
begin
  Result := AtomicCmpExchange(FQueued, 1, 0) = 0;
end;

procedure TStateLink.Dequeued;
begin
  AtomicExchange(FQueued, 0);
end;

procedure TStateLink.Cut;
begin
  FSource := nil;
end;

{ TAtlasIdeWelcomeState }

constructor TAtlasIdeWelcomeState.Create(const APage: TAtlasPageAccess; const ARegistry: IAtlasStatusRegistry;
  const AActions: TAtlasStateActions);
begin
  inherited Create;
  FPage := APage;
  FRegistry := ARegistry;
  FActions := AActions;
  FListener := -1;
end;

destructor TAtlasIdeWelcomeState.Destroy;
begin
  Stop;
  inherited;
end;

procedure TAtlasIdeWelcomeState.Check;
var
  mNext: TAtlasStateRows;
  mSignature: string;
  mShown: Boolean;
begin
  if FStopped then
  begin
    Exit;
  end;
  // Ausgeschaltet: nichts zu tun; die Willkommensseite fragt den Schalter beim nächsten Sync selbst.
  if not FPage.Settings.Current().WelcomePageStatusTile then
  begin
    Exit;
  end;
  mNext := Rows;
  mSignature := FPage.Cards.StateSignature(mNext);
  mShown := ShouldShow(mNext);
  if mShown <> FShown then
  begin
    // onlyProblems: Die Kachel erscheint oder verschwindet; die Willkommensseite ordnet neu.
    FShown := mShown;
    FSignature := mSignature;
    FPage.Sections.Changed;
    Exit;
  end;
  if mSignature = FSignature then
  begin
    Exit;
  end;
  FSignature := mSignature;
  // Nur dieser Bereich: Die Frames lesen die Zeilen neu und zeichnen (Invalidate).
  FPage.Sections.Changed(TAtlasWelcomeIds.cState);
end;

function TAtlasIdeWelcomeState.ShouldShow(const ARows: TAtlasStateRows): Boolean;
var
  mSettings: TAtlasWelcomeValues;
begin
  mSettings := FPage.Settings.Current();
  Result := FPage.Cards.StateVisible(mSettings.WelcomePageStatusTile,
    mSettings.WelcomePageStatusTileOnlyProblems, ARows);
end;

class function TAtlasIdeWelcomeState.CreateForHost(const APage: TAtlasPageAccess): TAtlasIdeWelcomeState;
var
  mActions: TAtlasStateActions;
begin
  mActions := Default(TAtlasStateActions);
  mActions.Restart :=
    procedure
    begin
      TAtlasIdeHost.RestartServer;
    end;
  mActions.Settings :=
    procedure
    begin
      TAtlasIdeHost.OpenOptions;
    end;
  mActions.LogFolder :=
    procedure
    begin
      TAtlasIdeHost.OpenLogFolder;
    end;
  mActions.Update :=
    procedure
    begin
      TAtlasIdeHost.OpenUpdate;
    end;
  Result := TAtlasIdeWelcomeState.Create(APage, TAtlasStatusRegistry.Default, mActions);
end;

procedure TAtlasIdeWelcomeState.Start;
var
  mLink: IAtlasStateLink;
begin
  FStopped := False;
  // Je Start eine neue: Eine Prüfung, die das Abmelden des Moduls verworfen hat, meldet sich nie zurück (#3926).
  mLink := TStateLink.Create(Self);
  FLink := mLink;
  FSignature := FPage.Cards.StateSignature(Rows);
  FShown := ShouldShow(Rows);
  FPage.Sections.Add(Section);
  if FRegistry <> nil then
  begin
    FListener := FRegistry.AddListener(
      procedure
      begin
        // Aus jedem Thread: verglichen und gemeldet wird im Hauptthread, höchstens eine Prüfung unterwegs.
        if not mLink.TryQueue then
        begin
          Exit;
        end;
        TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomeUpdates,
          procedure
          begin
            mLink.Dequeued;
            if mLink.Source <> nil then
            begin
              TAtlasGuard.Run(TAtlasFeature.WelcomeUpdates,
                procedure
                begin
                  mLink.Source.Check;
                end);
            end;
          end);
      end);
  end;
end;

procedure TAtlasIdeWelcomeState.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  if FLink <> nil then
  begin
    FLink.Cut;
    FLink := nil;
  end;
  if (FRegistry <> nil) and (FListener >= 0) then
  begin
    FRegistry.RemoveListener(FListener);
  end;
  FListener := -1;
  FPage.Sections.Remove(TAtlasWelcomeIds.cState);
end;

function TAtlasIdeWelcomeState.Section: TAtlasWelcomeSection;
var
  mLink: IAtlasStateLink;
begin
  mLink := FLink;
  Result := TAtlasWelcomeSection.Create(TAtlasWelcomeIds.cState,
    TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeStateTitle),
    cOrder, TAtlasWelcomeColumn.Right,
    function: Boolean
    begin
      // welcomePage.statusTile; mit onlyProblems nur bei einer gelben oder roten Zeile.
      Result := False;
      if (mLink <> nil) and (mLink.Source <> nil) then
      begin
        Result := mLink.Source.ShouldShow(mLink.Source.Rows);
        // Was die Willkommensseite zuletzt gefragt hat (auch nach geänderten Einstellungen), ist der Stand für Check.
        mLink.Source.FShown := Result;
      end;
    end);
end;

function TAtlasIdeWelcomeState.Rows: TAtlasStateRows;
begin
  Result := nil;
  if FRegistry <> nil then
  begin
    Result := FPage.Cards.StateRows(FRegistry.Items);
  end;
end;

procedure TAtlasIdeWelcomeState.RunRow(const AId: string);
var
  mItem: IAtlasStatusItem;
begin
  if FStopped or (FRegistry = nil) then
  begin
    Exit;
  end;
  mItem := FRegistry.Find(AId);
  if (mItem = nil) or not mItem.HasAction then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      mItem.Execute;
    end);
end;

procedure TAtlasIdeWelcomeState.Run(AButton: TAtlasStateButton);
var
  mAction: TProc;
begin
  if FStopped then
  begin
    Exit;
  end;
  case AButton of
    TAtlasStateButton.Restart:
      mAction := FActions.Restart;
    TAtlasStateButton.Settings:
      mAction := FActions.Settings;
    TAtlasStateButton.LogFolder:
      mAction := FActions.LogFolder;
  else
    mAction := FActions.Update;
  end;
  if not Assigned(mAction) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      mAction();
    end);
end;

end.
