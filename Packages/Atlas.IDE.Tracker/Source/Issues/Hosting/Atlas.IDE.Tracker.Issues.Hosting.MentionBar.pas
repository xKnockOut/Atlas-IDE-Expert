/// <summary>Leiste über einer Unit, die offene Issues nennen.</summary>
/// <remarks>
/// Offene Issues im Code (#2139): „2 offene Issues nennen diese Unit: #2122 …“ mit den
/// Knöpfen „Anzeigen“ (Liste mit den Stellen im Ergebnisfenster) und „Für diese Unit
/// ausblenden“ (bleibt über einen Neustart; der Befehl „Offene Issues zu dieser Unit“
/// blendet sie wieder ein). Ohne Nennung steht keine Leiste da. Anzahl und Titel liefert
/// IAtlasIssueMentions, Fläche und Klicks TAtlasNoticeBars. Gesichert über
/// TAtlasFeature.IssueMentions. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MentionBar;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.NoticeBar,
  Atlas.ToolsApi.EditorBars.Notices,
  Atlas.IDE.Tracker.Issues.Contract.Mentions;

type
  /// <summary>Zeigt die Leisten und führt ihre Knöpfe aus.</summary>
  TAtlasIdeMentionBar = class
  private
    FMentions: TFunc<IAtlasIssueMentions>;
    FShow: TProc<string>;
    FBars: TAtlasNoticeBars;
    /// <summary>Hinweis zur Datei im vordersten Editor; False ohne Nennung.</summary>
    function ViewOf(const AFileName: string; out AView: TAtlasNoticeView): Boolean;
    /// <summary>Knopf AButton der Leiste zu AFileName gedrückt.</summary>
    procedure Clicked(const AFileName: string; AButton: Integer);
  public
    /// <summary>AMentions: Nennungen, liefert nil, wenn die Funktion aus ist; AShow zeigt die Liste zu einer
    /// Datei. Beginnt sofort.</summary>
    constructor Create(const AMentions: TFunc<IAtlasIssueMentions>; const AShow: TProc<string>);
    /// <summary>Nimmt die Leisten weg.</summary>
    destructor Destroy; override;
    /// <summary>Farben der Leisten neu (Thema oder Einstellung geändert).</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

type
{$SCOPEDENUMS ON}
  /// <summary>Knöpfe der Leiste in ihrer Reihenfolge.</summary>
  TBarButton = (Show, Hide);
{$SCOPEDENUMS OFF}

/// <summary>Farben der Leiste nach Thema und editor.breadcrumbs.ideColors.</summary>
function BarColors: TAtlasColors;
begin
  Result := TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors);
end;

{ TAtlasIdeMentionBar }

constructor TAtlasIdeMentionBar.Create(const AMentions: TFunc<IAtlasIssueMentions>; const AShow: TProc<string>);
var
  mHooks: TAtlasNoticeHooks;
begin
  inherited Create;
  FMentions := AMentions;
  FShow := AShow;
  mHooks.Source := ViewOf;
  mHooks.Click := Clicked;
  mHooks.Colors := BarColors;
  FBars := TAtlasNoticeBars.Create('OffeneIssues', TAtlasFeature.IssueMentions, mHooks); // german-ok Protokoll
  TAtlasUiTheme.Subscribe(Self, ApplyTheme);
end;

destructor TAtlasIdeMentionBar.Destroy;
begin
  TAtlasUiTheme.Unsubscribe(Self);
  FBars.Free;
  inherited Destroy;
end;

procedure TAtlasIdeMentionBar.ApplyTheme;
begin
  FBars.ApplyTheme;
end;

function TAtlasIdeMentionBar.ViewOf(const AFileName: string; out AView: TAtlasNoticeView): Boolean;
var
  mMentions: IAtlasIssueMentions;
  mBar: TAtlasMentionBar;
begin
  AView := Default(TAtlasNoticeView);
  mMentions := FMentions();
  Result := (mMentions <> nil) and mMentions.BarOf(AFileName, mBar);
  if not Result then
  begin
    Exit;
  end;
  AView.Key := AFileName;
  AView.Text := TAtlasMentionBarStrings.BarText(mBar.Count, mBar.List);
  AView.Buttons := TArray<TAtlasNoticeButton>.Create(
    TAtlasNoticeButton.Create(TAtlasMentionBarStrings.Text(TAtlasMentionBarTextId.ShowButton),
      TAtlasMentionBarStrings.Text(TAtlasMentionBarTextId.ShowHint)),
    TAtlasNoticeButton.Create(TAtlasMentionBarStrings.Text(TAtlasMentionBarTextId.HideButton),
      TAtlasMentionBarStrings.Text(TAtlasMentionBarTextId.HideHint)));
end;

procedure TAtlasIdeMentionBar.Clicked(const AFileName: string; AButton: Integer);
var
  mMentions: IAtlasIssueMentions;
begin
  mMentions := FMentions();
  if mMentions = nil then
  begin
    Exit;
  end;
  case TBarButton(AButton) of
    TBarButton.Show:
      FShow(AFileName);
    TBarButton.Hide:
      mMentions.SetHidden(AFileName, True);
  end;
end;

end.
