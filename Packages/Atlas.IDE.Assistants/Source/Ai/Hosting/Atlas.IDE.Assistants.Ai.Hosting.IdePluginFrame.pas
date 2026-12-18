/// <summary>Kurze Seite des Eintrags „Atlas (…)“ unter Tools › Optionen › Smart CodeInsight.</summary>
/// <remarks>
/// Kurze Seite des Eintrags „Atlas (…)“ unter Tools › Optionen › Smart CodeInsight (#2745): Anbieter und Modell,
/// Anfragen heute und „In Atlas einrichten …“. Die Einstellungen selbst stehen nur auf der Seite Atlas ›
/// KI-Assistenten (eine Stelle); die IDE bekommt den Rahmen über den Adapter
/// Atlas.IDE.Assistants.Ai.Hosting.IdePlugin, der ihn um die Schnittstelle der IDE ergänzt. Was die Seite zeigt und
/// ihre Zeilen stehen in Atlas.IDE.Assistants.Ai.Hosting.IdePluginView.</remarks>
unit Atlas.IDE.Assistants.Ai.Hosting.IdePluginFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.IDE.Assistants.Ai.Hosting.IdePluginView;

type
  TAtlasAssistantsIdePluginFrame = class(TFrame)
  private
    FProvider: TLabel;
    FToday: TLabel;
    FHint: TLabel;
    FOpen: TButton;
    FOnOpenAtlas: TProc;
    /// <summary>Knopf „In Atlas einrichten …“: an OnOpenAtlas melden.</summary>
    procedure OpenClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeilen der Seite aus AView setzen.</summary>
    procedure ShowView(const AView: TAtlasIdePluginFrameView);
    /// <summary>Klick auf „In Atlas einrichten …“.</summary>
    property OnOpenAtlas: TProc read FOnOpenAtlas write FOnOpenAtlas;
    /// <summary>Zeile mit Anbieter und Modell.</summary>
    property ProviderLabel: TLabel read FProvider;
    /// <summary>Zeile mit den Anfragen heute.</summary>
    property TodayLabel: TLabel read FToday;
    /// <summary>Knopf „In Atlas einrichten …“.</summary>
    property OpenButton: TButton read FOpen;
  end;

implementation

uses
  Atlas.IDE.Assistants.Ai.Hosting.Texts;

{$R *.dfm}

const
  cLeft = 8;
  cLineHeight = 20;
  cTextWidth = 460;
  cButtonWidth = 180;
  cButtonHeight = 25;
  /// <summary>Knopf unter den drei Textzeilen, mit etwas Abstand.</summary>
  cButtonTop = cLeft + 3 * cLineHeight + 4;

/// <summary>Lage in Pixeln bei 96 dpi, an die Auflösung des Steuerelements angepasst.</summary>
procedure PlaceScaled(AControl: TControl; ALeft, ATop, AWidth, AHeight: Integer);
begin
  AControl.SetBounds(AControl.ScaleValue(ALeft), AControl.ScaleValue(ATop), AControl.ScaleValue(AWidth),
    AControl.ScaleValue(AHeight));
end;

function NewLabel(AOwner: TAtlasAssistantsIdePluginFrame; ATop: Integer): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Parent := AOwner;
  Result.ShowAccelChar := False;
  PlaceScaled(Result, cLeft, ATop, cTextWidth, cLineHeight);
end;

{ TAtlasAssistantsIdePluginFrame }

constructor TAtlasAssistantsIdePluginFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FProvider := NewLabel(Self, cLeft);
  FToday := NewLabel(Self, cLeft + cLineHeight);
  FHint := NewLabel(Self, cLeft + 2 * cLineHeight);
  FHint.Caption := TAtlasAiViewStrings.Text(TAtlasAiViewTextId.FrameHint);
  FOpen := TButton.Create(Self);
  FOpen.Parent := Self;
  FOpen.Caption := TAtlasAiViewStrings.Text(TAtlasAiViewTextId.FrameOpenAtlas);
  PlaceScaled(FOpen, cLeft, cButtonTop, cButtonWidth, cButtonHeight);
  FOpen.OnClick := OpenClick;
end;

procedure TAtlasAssistantsIdePluginFrame.ShowView(const AView: TAtlasIdePluginFrameView);
begin
  FProvider.Caption := TAtlasIdePluginTexts.ProviderText(AView);
  FToday.Caption := TAtlasIdePluginTexts.TodayText(AView);
end;

procedure TAtlasAssistantsIdePluginFrame.OpenClick(Sender: TObject);
begin
  if Assigned(FOnOpenAtlas) then
  begin
    FOnOpenAtlas();
  end;
end;

end.
