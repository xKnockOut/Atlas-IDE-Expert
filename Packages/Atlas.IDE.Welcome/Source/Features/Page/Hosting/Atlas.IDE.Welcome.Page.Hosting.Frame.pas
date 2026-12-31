/// <summary>Frames der Atlas-Willkommensseite: Basis, Bereich mit Titelzeile, Tastatur und Fabrik der
/// Ansichten.</summary>
/// <remarks>
/// Frames der Atlas-Willkommensseite (#753):
/// - TAtlasWelcomeCanvas: Zeichenfläche, Alias von TAtlasStyledCanvas (Atlas.Vcl.Theme.Canvas).
/// - TAtlasWelcomeRow, TAtlasWelcomeMarks: gemeinsame Maße und Markenfarben der Bereiche.
/// - TAtlasWelcomeFrame: Basis mit .dfm; abgeleitete Frames (Kopf, Bereiche,
///   Atlas-Layout) brauchen dadurch keine eigene. Der Name aus der .dfm wird
///   gelöscht, damit mehrere Frames denselben Besitzer haben dürfen.
/// - TAtlasWelcomeSectionFrame: Bereich mit Titelzeile (nur im Atlas-Layout und
///   im Fenster „Atlas-Start“; auf der Willkommensseite der IDE trägt der
///   Rahmen der IDE den Titel) und Inhaltsfläche Body. Die Bereiche
///   leiten davon ab und überschreiben UpdateContent und BodyHeight.
/// - TAtlasWelcomeViews: Kennung → Fabrik der Frames. Jeder Bereich meldet seine
///   Fabrik an; Willkommensseite und „Atlas-Start“ erzeugen daraus ihre Frames.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Frame;

interface

uses
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Canvas;

type
  /// <summary>Zeichenfläche der Bereiche ohne Flackern (Atlas.Vcl.Theme.Canvas).</summary>
  TAtlasWelcomeCanvas = TAtlasStyledCanvas;

  /// <summary>Maße der zweizeiligen Einträge (Projekte, Weiterarbeiten, Ungesichert) in logischen Pixeln bei
  /// 96 dpi, gezählt ab der Oberkante des Eintrags; skaliert über ScaleValue des Frames.</summary>
  TAtlasWelcomeRow = record
  public const
    /// <summary>Erste Zeile (fetter Name) von oben bis unten.</summary>
    cNameTop = 3;
    cNameBottom = 21;
    /// <summary>Zweite Zeile (Detail) von oben bis unten.</summary>
    cDetailTop = 23;
    cDetailBottom = 41;
    /// <summary>Oberkante der farbigen Marke vor dem Namen und Abstand zwischen Marke und Text.</summary>
    cDotTop = 6;
    cDotGap = 6;
    /// <summary>Abstand nach dem fetten Namen bis zum Zusatz (Zweig).</summary>
    cNameGap = 8;
    /// <summary>Radius der Ecken der Knöpfe in einem Eintrag.</summary>
    cButtonRadius = 6;
    /// <summary>Oberkante des Hinweises, wenn es keine Einträge gibt.</summary>
    cEmptyTop = 4;
    /// <summary>Platz links der Schnellaktionen, der für den Namen mindestens bleibt.</summary>
    cQuickActionsLeft = 80;
    /// <summary>Breite des Balkens am linken Rand des gewählten Eintrags.</summary>
    cSelectionBar = 3;
  end;

  /// <summary>Farben der Marken (#592): kräftige Töne mit weißer Schrift, lesbar im hellen und im dunklen
  /// Thema; grün, gelb, rot, grau.</summary>
  TAtlasWelcomeMarks = record
  public const
    cGood = TColor($0043A02E);
    cWarning = TColor($001A8CC9);
    cError = TColor($002E22CF);
    cNeutral = TColor($00817666);
  end;

  /// <summary>Steuerelement der Willkommensseite, das Tasten vor den Tastenkürzeln des Hauptfensters in HandleKey
  /// sieht; nicht behandelte gehen den üblichen Weg. Mit FSystemKeys auch Tasten mit Alt.</summary>
  TAtlasWelcomeKeyControl = class(TCustomControl)
  private
    /// <summary>Tasten an HandleKey geben; was es nicht behandelt, geht an die VCL.</summary>
    procedure CNKeyDown(var Message: TWMKeyDown); message CN_KEYDOWN;
    /// <summary>Systemtasten an HandleKey geben, wenn eingeschaltet.</summary>
    procedure CNSysKeyDown(var Message: TWMKeyDown); message CN_SYSKEYDOWN;
  protected
    FSystemKeys: Boolean;
  public
    /// <summary>Taste wie gedrückt; True, wenn sie verarbeitet wurde (auch für Tests).</summary>
    function HandleKey(AKey: Word; AShift: TShiftState): Boolean; virtual; abstract;
  end;

  TAtlasWelcomeFrame = class(TFrame)
  private
    FPendingUpdate: Boolean;
  protected
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Inhalt neu lesen und zeichnen; im Hauptthread.</summary>
    procedure UpdateContent; virtual;
    /// <summary>Hängt der Frame an einem Fenster? Vorher kein Messen von Text: Beschriftungen
    /// holen ihren Gerätekontext vom Elternfenster („kein übergeordnetes Fenster“). Ohne Fenster
    /// holt CreateWnd das UpdateContent nach.</summary>
    function HasWindow: Boolean;
  end;

  TAtlasWelcomeSectionFrame = class(TAtlasWelcomeFrame)
  public const
    cTitleHeight = 24;
    /// <summary>Höhe ohne eigene Angabe (logische Pixel).</summary>
    cDefaultBodyHeight = 120;
    /// <summary>Mindesthöhe der Bereiche, deren Höhe sich nach dem Inhalt richtet (logische Pixel).</summary>
    cMinBodyHeight = 40;
  private
    FSectionId: string;
    FTitleBar: TPanel;
    FTitle: TLabel;
    FBody: TPanel;
    FOnHeightChanged: TNotifyEvent;
    /// <summary>Ist die Titelzeile sichtbar?</summary>
    function GetShowTitle: Boolean;
    /// <summary>Zeigt oder verbirgt die Titelzeile.</summary>
    procedure SetShowTitle(AValue: Boolean);
    /// <summary>Text der Titelzeile.</summary>
    function GetTitle: string;
    /// <summary>Setzt den Text der Titelzeile.</summary>
    procedure SetTitle(const AValue: string);
  protected
    /// <summary>Höhe des Inhalts in Pixeln bei der aktuellen Skalierung.</summary>
    function BodyHeight: Integer; virtual;
    /// <summary>Der Inhalt braucht eine andere Höhe (z. B. aufgeklappt, #756); meldet OnHeightChanged.</summary>
    procedure HeightChanged;
    /// <summary>AArrange neu ordnen lassen (nach neuer Breite); ändert sich dabei AContentHeight (anderer Umbruch),
    /// meldet es HeightChanged, damit der Frame „Atlas“ die Spalten neu ordnet. AContentHeight ist das Feld, das
    /// AArrange setzt.</summary>
    procedure Rearrange(const AArrange: TProc; var AContentHeight: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Höhe, die der Frame im Atlas-Layout braucht (Titel plus Inhalt).</summary>
    function PreferredHeight: Integer;
    /// <summary>Kennung des Bereichs.</summary>
    property SectionId: string read FSectionId write FSectionId;
    /// <summary>Text der Titelzeile.</summary>
    property Title: string read GetTitle write SetTitle;
    /// <summary>Titelzeile zeigen (nur im Atlas-Layout und im Fenster „Atlas-Start“).</summary>
    property ShowTitle: Boolean read GetShowTitle write SetShowTitle;
    /// <summary>Hierhin legen Bereiche ihren Inhalt.</summary>
    property Body: TPanel read FBody;
    /// <summary>Beschriftung der Titelzeile.</summary>
    property TitleLabel: TLabel read FTitle;
    /// <summary>Titelzeile; „Seite anpassen“ (#767) legt Griff und Werkzeuge hinein.</summary>
    property TitleBar: TPanel read FTitleBar;
    /// <summary>Der Frame „Atlas“ ordnet daraufhin die Spalten neu.</summary>
    property OnHeightChanged: TNotifyEvent read FOnHeightChanged write FOnHeightChanged;
  end;

  TAtlasWelcomeViewFactory = reference to function(AOwner: TComponent): TAtlasWelcomeSectionFrame;

  /// <summary>Verzeichnis der Bereiche, die einen Frame anlegen können. Die Composition erzeugt es je Start der Seite;
  /// Tafeln und Seite fragen es.</summary>
  IAtlasWelcomeViews = interface
    ['{7D0B6C0E-52E6-4E0B-9F0C-6B5D1A8E3C94}']
    /// <summary>Meldet die Fabrik AFactory für den Bereich AId an; ersetzt eine vorhandene.</summary>
    procedure Register(const AId: string; const AFactory: TAtlasWelcomeViewFactory);
    /// <summary>Meldet AId ab; ohne Anmeldung nichts.</summary>
    procedure Unregister(const AId: string);
    /// <summary>Gibt es eine Fabrik für den Bereich AId?</summary>
    function Exists(const AId: string): Boolean;
    /// <summary>Neuer Frame für AId mit SectionId; nil ohne Fabrik.</summary>
    function CreateView(const AId: string; AOwner: TComponent): TAtlasWelcomeSectionFrame;
  end;

  TAtlasWelcomeViews = class(TInterfacedObject, IAtlasWelcomeViews)
  private
    FFactories: TDictionary<string, TAtlasWelcomeViewFactory>;
  public
    /// <summary>Leeres Verzeichnis; Kennungen gelten ohne Groß- und Kleinschreibung.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Register(const AId: string; const AFactory: TAtlasWelcomeViewFactory);
    /// <inheritdoc/>
    procedure Unregister(const AId: string);
    /// <inheritdoc/>
    function Exists(const AId: string): Boolean;
    /// <inheritdoc/>
    function CreateView(const AId: string; AOwner: TComponent): TAtlasWelcomeSectionFrame;
  end;

implementation

uses
  Atlas.Vcl.Controls.Helpers;

const
  /// <summary>Oberkante des Titels in der Titelzeile (logische Pixel bei 96 dpi).</summary>
  cTitleTop = 4;

{$R *.dfm}

{ TAtlasWelcomeKeyControl }

procedure TAtlasWelcomeKeyControl.CNKeyDown(var Message: TWMKeyDown);
begin
  if not TAtlasControls.KeyHandled(Message, HandleKey) then
  begin
    inherited;
  end;
end;

procedure TAtlasWelcomeKeyControl.CNSysKeyDown(var Message: TWMKeyDown);
begin
  if not FSystemKeys or not TAtlasControls.KeyHandled(Message, HandleKey) then
  begin
    inherited;
  end;
end;

{ TAtlasWelcomeFrame }

constructor TAtlasWelcomeFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Mehrere Frames unter einem Besitzer: kein fester Name aus der .dfm.
  Name := '';
  ParentBackground := True;
end;

procedure TAtlasWelcomeFrame.CreateWnd;
begin
  inherited;
  if FPendingUpdate then
  begin
    FPendingUpdate := False;
    UpdateContent;
  end;
end;

procedure TAtlasWelcomeFrame.UpdateContent;
begin
  Invalidate;
end;

function TAtlasWelcomeFrame.HasWindow: Boolean;
begin
  Result := TAtlasControls.WindowOrPending(Self, FPendingUpdate);
end;

{ TAtlasWelcomeSectionFrame }

constructor TAtlasWelcomeSectionFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTitleBar := TPanel.Create(Self);
  FTitleBar.Parent := Self;
  FTitleBar.Align := alTop;
  FTitleBar.BevelOuter := bvNone;
  FTitleBar.ParentBackground := True;
  FTitleBar.Height := FTitleBar.ScaleValue(cTitleHeight);
  FTitle := TLabel.Create(Self);
  FTitle.Parent := FTitleBar;
  FTitle.Left := FTitle.ScaleValue(2);
  FTitle.Top := FTitle.ScaleValue(cTitleTop);
  FTitle.Font.Style := [fsBold];
  FBody := TPanel.Create(Self);
  FBody.Parent := Self;
  FBody.Align := alClient;
  FBody.BevelOuter := bvNone;
  FBody.ParentBackground := True;
end;

function TAtlasWelcomeSectionFrame.GetTitle: string;
begin
  Result := FTitle.Caption;
end;

procedure TAtlasWelcomeSectionFrame.SetTitle(const AValue: string);
begin
  FTitle.Caption := AValue;
end;

function TAtlasWelcomeSectionFrame.GetShowTitle: Boolean;
begin
  Result := FTitleBar.Visible;
end;

procedure TAtlasWelcomeSectionFrame.SetShowTitle(AValue: Boolean);
begin
  FTitleBar.Visible := AValue;
end;

function TAtlasWelcomeSectionFrame.BodyHeight: Integer;
begin
  Result := cDefaultBodyHeight;
end;

procedure TAtlasWelcomeSectionFrame.HeightChanged;
begin
  if Assigned(FOnHeightChanged) then
  begin
    FOnHeightChanged(Self);
  end;
end;

procedure TAtlasWelcomeSectionFrame.Rearrange(const AArrange: TProc; var AContentHeight: Integer);
var
  mOldHeight: Integer;
begin
  mOldHeight := AContentHeight;
  AArrange();
  if mOldHeight <> AContentHeight then
  begin
    HeightChanged;
  end;
end;

function TAtlasWelcomeSectionFrame.PreferredHeight: Integer;
begin
  Result := BodyHeight;
  if ShowTitle then
  begin
    Inc(Result, FTitleBar.Height);
  end;
end;

{ TAtlasWelcomeViews }

constructor TAtlasWelcomeViews.Create;
begin
  inherited Create;
  FFactories := TDictionary<string, TAtlasWelcomeViewFactory>.Create;
end;

destructor TAtlasWelcomeViews.Destroy;
begin
  FFactories.Free;
  inherited Destroy;
end;

procedure TAtlasWelcomeViews.Register(const AId: string; const AFactory: TAtlasWelcomeViewFactory);
begin
  FFactories.AddOrSetValue(LowerCase(AId), AFactory);
end;

procedure TAtlasWelcomeViews.Unregister(const AId: string);
begin
  FFactories.Remove(LowerCase(AId));
end;

function TAtlasWelcomeViews.Exists(const AId: string): Boolean;
begin
  Result := FFactories.ContainsKey(LowerCase(AId));
end;

function TAtlasWelcomeViews.CreateView(const AId: string; AOwner: TComponent): TAtlasWelcomeSectionFrame;
var
  mFactory: TAtlasWelcomeViewFactory;
begin
  Result := nil;
  if not FFactories.TryGetValue(LowerCase(AId), mFactory) then
  begin
    Exit;
  end;
  Result := mFactory(AOwner);
  if Result <> nil then
  begin
    Result.SectionId := AId;
  end;
end;

end.
