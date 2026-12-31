/// <summary>Kommentarfeld von Atlas, reine VCL ohne Open Tools API: Vorschläge, Entwurf, Vorschau und
/// Befehle.</summary>
/// <remarks>
/// Kommentarfeld von Atlas (#1278), reine VCL ohne Open Tools API, für die
/// Vorschau (#1264) und den Beenden-Dialog (#1266); Beschreibung (#1268) und
/// Rückfrage beim Ziehen (#1272) setzen es genauso ein:
///   ┌──────────────────────────────────────────────┐
///   │ Behoben in 4f2c9e1, @an                      │  Memo (Markdown)
///   │   ┌──────────────────────────┐               │
///   │   │ (AB) @anna · Anna Berger │               │  Vorschläge an der
///   │   │ (AK) @andreas · Andreas… │               │  Schreibmarke
///   └───┴──────────────────────────┴───────────────┘
///   [Vorschau] [Textbaustein ▾]   Entwurf gespeichert  [Verwerfen]
/// - "@" mit Buchstaben schlägt Benutzer vor, "#…" bzw. "ATL-…" Issues (über
///   IAtlasCommentAssist im Hintergrund, 300 ms nach der letzten Eingabe).
///   Pfeile wählen, Enter oder Tab fügen ein, Esc schließt die Liste.
/// - Strg+Leer oder „Textbaustein ▾“: Textbausteine mit Platzhaltern.
/// - Strg+B fett, Strg+I kursiv, Strg+Umschalt+K Code-Block (pascal);
///   „Vorschau“ setzt den Text mit demselben Renderer wie die Vorschau (#1264).
/// - Entwurf: beim Binden angeboten (leeres Feld: gleich eingesetzt, sonst
///   „Übernehmen“), 2 s nach der letzten Änderung und beim Lösen gespeichert,
///   nach dem Senden (Sent) gelöscht. Unveränderte Vorgaben (Vorlage des
///   Beenden-Dialogs) werden nicht als Entwurf gespeichert.
/// - Strg+Enter löst OnSend aus, Esc (ohne Liste) OnCancel.
/// - Enhanced = False (issues.commentEditor aus): ein einfaches Textfeld wie
///   bisher, nur Strg+Enter sendet.
/// Die Liste (TAtlasCommentSuggestList, Benutzer mit Bild bzw. Initialen, #2455)
/// liegt auf der Form (nicht im Feld), damit sie nicht abgeschnitten wird; das
/// Memo behält den Fokus. Was eine Taste bewirkt, Vorschläge,
/// Formatieren und die Vorschau entscheiden die Regeln (IAtlasCommentRules, Root),
/// die setzt, wer das Feld anlegt; Tasten, Formatieren und Textbausteine führt
/// TAtlasCommentCommands aus.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.CommentEditor;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.Hosting.AudiencePicker,
  Atlas.IDE.Tracker.Issues.Hosting.CommentSuggestList;

type
  TAtlasCommentEditor = class;

  /// <summary>Strg+B, Strg+I bzw. Strg+Umschalt+K.</summary>
  {$SCOPEDENUMS ON}
  TAtlasCommentStyle = (Bold, Italic, Code);
  {$SCOPEDENUMS OFF}

  /// <summary>Steuerelemente des Kommentarfelds; sie gehören dem Feld.</summary>
  TAtlasCommentEditorParts = record
    Memo: TMemo;
    Bar: TFlowPanel;
    PreviewButton: TButton;
    SnippetButton: TButton;
    /// <summary>Wer sieht den Kommentar? (#2436); ausgeblendet, solange BindAudience keine Auswahl bringt.</summary>
    Audience: TAtlasAudiencePicker;
    DraftNote: TLabel;
    DraftButton: TButton;
    Preview: TScrollBox;
  end;

  /// <summary>Strg+Enter (Send) und Esc ohne Liste (Cancel); nil = nichts.</summary>
  TAtlasCommentEditorEvents = record
    Send: TNotifyEvent;
    Cancel: TNotifyEvent;
    /// <summary>Ereignisse ASend und ACancel.</summary>
    constructor Create(const ASend, ACancel: TNotifyEvent);
  end;

  /// <summary>Vorschlagsliste an der Schreibmarke: Benutzer nach "@", Issues nach "#…" bzw. "ATL-…".</summary>
  TAtlasCommentSuggest = class
  public const
    cListWidth = 340;
  private
    FEditor: TAtlasCommentEditor;
    FList: TAtlasCommentSuggestList;
    FTimer: TTimer;
    FTrigger: TAtlasCommentTrigger;
    FUsers: TArray<TAtlasTrackerUser>;
    FIssues: TArray<TAtlasTrackerIssue>;
    FRows: TArray<string>;
    FSelected: Integer;
    FKind: TAtlasCommentTriggerKind;
    FGeneration: Integer;
    FRequestDelay: Integer;
    /// <summary>Vorschläge zum Wort an der Schreibmarke beim Tracker abfragen.</summary>
    procedure Request;
    /// <summary>Auslöser an der Schreibmarke; None, wenn das Feld gerade nichts vorschlägt.</summary>
    function TriggerAt: TAtlasCommentTrigger;
    /// <summary>Antwort AUsers zu Erwähnungen übernehmen, sofern AGeneration noch aktuell ist.</summary>
    procedure UsersAnswered(AGeneration: Integer; const AUsers: TArray<TAtlasTrackerUser>);
    /// <summary>Antwort AIssues zu Issue-Verweisen übernehmen, sofern AGeneration noch aktuell ist.</summary>
    procedure IssuesAnswered(AGeneration: Integer; const AIssues: TArray<TAtlasTrackerIssue>);
    /// <summary>Liste mit den Zeilen ARows der Art AKind zeigen.</summary>
    procedure ShowRows(AKind: TAtlasCommentTriggerKind; const ARows: TArray<string>);
    /// <summary>Liste unter die Schreibmarke legen.</summary>
    procedure PlaceList;
    /// <summary>Klick in die Liste: Eintrag übernehmen.</summary>
    procedure ListClick(Sender: TObject);
    /// <summary>Personenbilder umgeschaltet: die offene Liste mit anderer Zeilenhöhe neu zeigen.</summary>
    procedure ListSwitched(Sender: TObject);
    /// <summary>Verzögerung abgelaufen: abfragen.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Klick ins Memo: Vorschläge zum neuen Wort.</summary>
    procedure MemoClick(Sender: TObject);
    /// <summary>Memo verlässt den Fokus: Liste schließen, außer beim Klick in die Liste.</summary>
    procedure MemoExit(Sender: TObject);
  public
    /// <summary>Vorschläge für das Kommentarfeld AEditor.</summary>
    constructor Create(AEditor: TAtlasCommentEditor);
    destructor Destroy; override;
    /// <summary>Auslöser an der Schreibmarke neu bestimmen (nach Eingabe, für Tests auch direkt).</summary>
    procedure Check;
    /// <summary>Liste schließen und offene Anfragen verwerfen.</summary>
    procedure Hide;
    /// <summary>Vorschlag AIndex der Liste einfügen.</summary>
    procedure Accept(AIndex: Integer);
    /// <summary>Auswahl in der Liste um ADelta verschieben.</summary>
    procedure Move(ADelta: Integer);
    /// <summary>Ist die Liste offen?</summary>
    function Shown: Boolean;
    /// <summary>Wort an der Schreibmarke, zu dem vorgeschlagen wird.</summary>
    property Trigger: TAtlasCommentTrigger read FTrigger;
    /// <summary>Zeilen der Liste und die gewählte (-1 ohne).</summary>
    property Rows: TArray<string> read FRows;
    /// <summary>Index des gewählten Eintrags.</summary>
    property Selected: Integer read FSelected;
    /// <summary>Steuerelement der Liste auf der Form; nil bis zum ersten Vorschlag.</summary>
    property List: TAtlasCommentSuggestList read FList;
    /// <summary>Wartezeit vor der Anfrage (Vorgabe DelayMs des Felds); 0 fragt sofort (Tests).</summary>
    [TestSeam]
    property RequestDelay: Integer read FRequestDelay write FRequestDelay;
  end;

  /// <summary>Entwurf: beim Binden angeboten, 2 s nach der letzten Änderung und beim Lösen gespeichert, nach dem
  /// Senden gelöscht. Unveränderte Vorgaben gelten nicht als Entwurf.</summary>
  TAtlasCommentDraft = class
  public const
    /// <summary>Wartezeit nach der letzten Änderung bis zum Speichern.</summary>
    cDelayMs = 2000;
  private
    FEditor: TAtlasCommentEditor;
    FTimer: TTimer;
    FInitialText: string;
    FOffered: string;
    FRestored: Boolean;
    /// <summary>Gruppe des Entwurfs, bis die Auswahl sie übernommen hat (TakeGroup); leer = keine.</summary>
    FGroup: TAtlasCommentGroup;
    /// <summary>Andere Gruppe gewählt: Der Entwurf wird mit ihr neu gespeichert.</summary>
    procedure AudiencePicked(Sender: TObject);
    /// <summary>Verzögerung abgelaufen: geänderten Text als Entwurf sichern.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Hinweis AText mit Schalter AButton zeigen.</summary>
    procedure ShowNote(const AText, AButton: string);
    /// <summary>Schalter des Hinweises: angebotenen Entwurf übernehmen.</summary>
    procedure ButtonClick(Sender: TObject);
  public
    /// <summary>Entwurf für das Kommentarfeld AEditor.</summary>
    constructor Create(AEditor: TAtlasCommentEditor);
    destructor Destroy; override;
    /// <summary>Gebunden: Entwurf in ein leeres Feld setzen, sonst anbieten.</summary>
    procedure Offer;
    /// <summary>Steht der Entwurf im Feld, seine Gruppe in der gebundenen Auswahl wählen (#2436).</summary>
    procedure TakeGroup;
    /// <summary>Jetzt speichern, wenn sich der Text gegenüber der Vorgabe geändert hat.</summary>
    procedure Keep;
    /// <summary>Entwurf neu beginnen.</summary>
    procedure Restart;
    /// <summary>Gesendet: Entwurf löschen.</summary>
    procedure Discard;
    /// <summary>Angebot und Hinweis zurücksetzen; AInitial gilt als Vorgabe.</summary>
    procedure Reset(const AInitial: string);
    /// <summary>Weicht der Text vom Ausgangstext ab?</summary>
    function Changed: Boolean;
    /// <summary>Wartet eine Änderung noch auf das Speichern?</summary>
    function Waiting: Boolean;
    /// <summary>Entwurf, der angeboten, aber nicht eingesetzt wurde; '' ohne.</summary>
    property Offered: string read FOffered;
  end;

  /// <summary>Vorschau des Texts mit demselben Renderer wie die Issue-Vorschau (#1264).</summary>
  TAtlasCommentPreview = class
  private
    FBox: TScrollBox;
    FParts: TList<TControl>;
    FColors: TAtlasColors;
    FMono: TFont;
    FText: string;
    FRules: IAtlasCommentRules;
    /// <summary>AControl unten im Feld anfügen.</summary>
    procedure Place(AControl: TControl);
    /// <summary>Schrift AValue für Code übernehmen.</summary>
    procedure SetMono(AValue: TFont);
  public
    /// <summary>Vorschau im Feld ABox.</summary>
    constructor Create(ABox: TScrollBox);
    destructor Destroy; override;
    /// <summary>Vorschau des Texts AText aufbauen.</summary>
    procedure Build(const AText: string);
    /// <summary>Vorschau leeren.</summary>
    procedure Clear;
    /// <summary>Farben AColors übernehmen.</summary>
    procedure ApplyColors(const AColors: TAtlasColors);
    /// <summary>Schrift für Code.</summary>
    property Mono: TFont read FMono write SetMono;
    /// <summary>Zerlegt das Markdown; ohne zeigt die Vorschau nur den Hinweis bei leerem Text.</summary>
    property Rules: IAtlasCommentRules read FRules write FRules;
  end;

  /// <summary>Befehle des Felds: Tasten (IAtlasCommentRules), Formatieren und Textbausteine (Menü, Einfügen mit
  /// den Werten der Platzhalter); Lock sperrt das Feld samt Befehlen.</summary>
  TAtlasCommentCommands = class
  private
    FEditor: TAtlasCommentEditor;
    FMenu: TPopupMenu;
    FSwallowChar: Boolean;
    /// <summary>Grund der Sperre mangels Recht (#2437); '' = frei.</summary>
    FLockReason: string;
    /// <summary>Taste im Memo: Tastenkürzel ausführen.</summary>
    procedure MemoKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Zeichen der ausgeführten Taste verschlucken.</summary>
    procedure MemoKeyPress(Sender: TObject; var Key: Char);
    /// <summary>Befehl AKey ausführen.</summary>
    procedure Run(AKey: TAtlasCommentKey);
    /// <summary>Eintrag des Menüs: Baustein einfügen.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>Textbaustein mit den Werten der Platzhalter an der Schreibmarke einsetzen.</summary>
    procedure SnippetReady(const AText: string; const AValues: TAtlasCommentValues);
  public
    /// <summary>Befehle für das Kommentarfeld AEditor.</summary>
    constructor Create(AEditor: TAtlasCommentEditor);
    destructor Destroy; override;
    /// <summary>Fett, kursiv bzw. Code-Block auf die Auswahl anwenden.</summary>
    procedure ApplyStyle(AStyle: TAtlasCommentStyle);
    /// <summary>Menü der Textbausteine an AScreen zeigen.</summary>
    procedure PopupSnippets(const AScreen: TPoint);
    /// <summary>Textbaustein AIndex an der Schreibmarke einfügen (Platzhalter über die IDE).</summary>
    procedure InsertSnippet(AIndex: Integer);
    /// <summary>Feld nur lesend, solange AReadOnly gilt: beim Senden ohne Grund, mangels Recht (#2437) mit AReason als
    /// Tooltip. Der Text bleibt, lässt sich markieren und kopieren; Tasten, Vorschläge und Textbausteine ändern ihn
    /// nicht.</summary>
    procedure Lock(AReadOnly: Boolean; const AReason: string);
    /// <summary>Tooltip des Memos und Textbaustein-Knopf nach Sperre, Hilfen und Vorschau.</summary>
    procedure UpdateLock;
    /// <summary>Menü der Textbausteine.</summary>
    property Menu: TPopupMenu read FMenu;
  end;

  TAtlasCommentEditor = class(TCustomPanel)
  public const
    /// <summary>Wartezeit nach der letzten Eingabe bis zur Anfrage.</summary>
    cDelayMs = 300;
  private
    FParts: TAtlasCommentEditorParts;
    FSuggest: TAtlasCommentSuggest;
    FDraft: TAtlasCommentDraft;
    FPreview: TAtlasCommentPreview;
    FAssist: IAtlasCommentAssist;
    FRules: IAtlasCommentRules;
    FEnhanced: Boolean;
    FPreviewing: Boolean;
    FChanging: Boolean;
    FEvents: TAtlasCommentEditorEvents;
    FCommands: TAtlasCommentCommands;
    /// <summary>Leiste unten: Vorschau, Textbaustein, Hinweis und Knopf zum Entwurf. Fließend: Reihenfolge =
    /// Erzeugungsreihenfolge, bei schmalem Fenster Umbruch in weitere Zeilen.</summary>
    procedure AddBar;
    /// <summary>Memo und Vorschaukasten.</summary>
    procedure AddMemo;
    /// <summary>Text des Memos setzen, ohne dass es als Eingabe zählt.</summary>
    procedure SetMemoText(const AText: string);
    /// <summary>Text geändert: Vorschläge und Entwurf nachführen.</summary>
    procedure MemoChange(Sender: TObject);
    /// <summary>Vorschau und Textbaustein-Knopf.</summary>
    procedure ButtonClick(Sender: TObject);
    /// <summary>Leiste und Hilfen ein- oder ausschalten.</summary>
    procedure SetEnhanced(AValue: Boolean);
    /// <summary>Zwischen Vorschau und Bearbeiten umschalten.</summary>
    procedure SetPreviewing(AValue: Boolean);
    /// <summary>Regeln AValue setzen.</summary>
    procedure SetRules(const AValue: IAtlasCommentRules);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>An Tracker, Issue und Feld binden (über AAssist); bietet den Entwurf an. nil löst nur.</summary>
    procedure Bind(const AAssist: IAtlasCommentAssist);
    /// <summary>Auswahl AChoice, wer den Kommentar sieht (#2436), in der Leiste zeigen, auch am schlichten Feld; nil
    /// blendet sie aus. Die Wahl steht in AChoice.</summary>
    procedure BindAudience(const AChoice: IAtlasAudienceChoice);
    /// <summary>Entwurf speichern und lösen (Wechsel des Issues, Schließen).</summary>
    procedure Unbind;
    /// <summary>Gesendet: Entwurf löschen, Feld leeren.</summary>
    procedure Sent;
    /// <summary>Vorgabe setzen (Zeilen mit #10 oder #13#10); gilt nicht als Entwurf.</summary>
    procedure SetText(const AText: string);
    /// <summary>Bearbeiteten Text setzen, Auswahl wiederherstellen, Entwurf vormerken.</summary>
    procedure ApplyEdit(const AText: string; AStart, ALength: Integer);
    /// <summary>Text mit #10 als Zeilenumbruch, wie er an den Tracker geht.</summary>
    function Text: string;
    /// <summary>Eingabefeld.</summary>
    property Memo: TMemo read FParts.Memo;
    /// <summary>Steuerelemente.</summary>
    property Parts: TAtlasCommentEditorParts read FParts;
    /// <summary>Hilfen beim Tracker; nil ohne.</summary>
    property Assist: IAtlasCommentAssist read FAssist;
    /// <summary>Entscheidungen des Felds (Tasten, Formatieren, Vorschläge, Vorschau); wer das Feld anlegt, setzt
    /// sie. Ohne bleibt es ein schlichtes Memo.</summary>
    property Rules: IAtlasCommentRules read FRules write SetRules;
    /// <summary>issues.commentEditor: Ergänzung, Textbausteine, Vorschau und Entwürfe.</summary>
    property Enhanced: Boolean read FEnhanced write SetEnhanced;
    /// <summary>Wird die Vorschau gezeigt?</summary>
    property Previewing: Boolean read FPreviewing write SetPreviewing;
    /// <summary>Vorschläge.</summary>
    property Suggest: TAtlasCommentSuggest read FSuggest;
    /// <summary>Entwurf.</summary>
    property Draft: TAtlasCommentDraft read FDraft;
    /// <summary>Vorschau.</summary>
    property Preview: TAtlasCommentPreview read FPreview;
    /// <summary>Ereignisse.</summary>
    property Events: TAtlasCommentEditorEvents read FEvents write FEvents;
    /// <summary>Befehle.</summary>
    property Commands: TAtlasCommentCommands read FCommands;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.DateUtils,
  System.UITypes,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.DocBox,
  Atlas.Vcl.Theme.Service,
  Atlas.Plugin.Markdown.Contract;

const
  /// <summary>Schriftgröße in Punkt: 72 je Zoll.</summary>
  cPointsPerInch = 72;
  /// <summary>Abstand der Vorschlagsliste unter der Zeile der Schreibmarke bei 96 dpi.</summary>
  cCaretGap = 4;
  /// <summary>Zeilenabstand der Vorschlagsliste über die Schrifthöhe hinaus bei 96 dpi.</summary>
  cLinePadding = 6;
  /// <summary>Rahmen der Vorschlagsliste oben und unten zusammen.</summary>
  cListBorder = 4;
  /// <summary>Abstand der Liste über der Schreibmarke, wenn sie unten keinen Platz hat.</summary>
  cAboveGap = 2;

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

function MemoText(const AText: string): string;
begin
  Result := AdjustLineBreaks(AText, tlbsCRLF);
end;

/// <summary>Fokus ins Memo, wenn es ihn nehmen kann.</summary>
procedure FocusMemo(AMemo: TMemo);
begin
  if AMemo.CanFocus and AMemo.Showing then
  begin
    AMemo.SetFocus;
  end;
end;

procedure Fire(const AEvent: TNotifyEvent; ASender: TObject);
begin
  if Assigned(AEvent) then
  begin
    AEvent(ASender);
  end;
end;

{ TAtlasCommentEditorEvents }

constructor TAtlasCommentEditorEvents.Create(const ASend, ACancel: TNotifyEvent);
begin
  Send := ASend;
  Cancel := ACancel;
end;

{ TAtlasCommentSuggest }

constructor TAtlasCommentSuggest.Create(AEditor: TAtlasCommentEditor);
begin
  inherited Create;
  FEditor := AEditor;
  FSelected := -1;
  FRequestDelay := TAtlasCommentEditor.cDelayMs;
  FTrigger := TAtlasCommentTrigger.None;
  // Der Zeitgeber gehört dem Feld; die Liste legt PlaceList auf der Form an.
  FTimer := TTimer.Create(AEditor);
  FTimer.Enabled := False;
  FTimer.Interval := TAtlasCommentEditor.cDelayMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasCommentSuggest.Destroy;
begin
  FTimer.Enabled := False;
  FTimer.OnTimer := nil;
  if FList <> nil then
  begin
    FList.OnClick := nil;
    FList.OnSwitched := nil;
  end;
  FRows := nil;
  FUsers := nil;
  FIssues := nil;
  inherited;
end;

procedure TAtlasCommentSuggest.Request;
var
  mSelf: TAtlasCommentSuggest;
  mGeneration: Integer;
begin
  FTimer.Enabled := False;
  if (FEditor.FAssist = nil) or (FTrigger.Kind = TAtlasCommentTriggerKind.None) then
  begin
    Exit;
  end;
  mSelf := Self;
  mGeneration := FGeneration;
  if FTrigger.Kind = TAtlasCommentTriggerKind.Mention then
  begin
    FEditor.FAssist.FindUsers(FTrigger.Text,
      procedure(const AUsers: TArray<TAtlasTrackerUser>)
      begin
        mSelf.UsersAnswered(mGeneration, AUsers);
      end);
  end
  else
  begin
    FEditor.FAssist.FindIssues(FTrigger.Query,
      procedure(const AIssues: TArray<TAtlasTrackerIssue>)
      begin
        mSelf.IssuesAnswered(mGeneration, AIssues);
      end);
  end;
end;

procedure TAtlasCommentSuggest.MemoClick(Sender: TObject);
begin
  // Die Schreibmarke kann in ein anderes Wort gesprungen sein.
  if Shown or (FTrigger.Kind <> TAtlasCommentTriggerKind.None) then
  begin
    Check;
  end;
end;

procedure TAtlasCommentSuggest.MemoExit(Sender: TObject);
var
  mForm: TCustomForm;
begin
  // Ein Klick in die Liste nimmt dem Memo den Fokus: dann bleibt sie offen.
  mForm := GetParentForm(FEditor);
  if (FList <> nil) and (mForm <> nil) and (mForm.ActiveControl = FList) then
  begin
    Exit;
  end;
  Hide;
end;

/// <summary>Erweitertes Feld mit Anfragen und Regeln (sonst keine Vorschläge).</summary>
function AssistReady(AEditor: TAtlasCommentEditor): Boolean;
begin
  Result := AEditor.Enhanced and (AEditor.Assist <> nil) and (AEditor.Rules <> nil);
end;

function TAtlasCommentSuggest.TriggerAt: TAtlasCommentTrigger;
var
  mMemo: TMemo;
begin
  mMemo := FEditor.Memo;
  if not AssistReady(FEditor) or mMemo.ReadOnly or FEditor.Previewing or (mMemo.SelLength > 0) then
  begin
    Result := TAtlasCommentTrigger.None;
  end
  else
  begin
    Result := FEditor.Rules.Trigger(mMemo.Text, mMemo.SelStart, FEditor.Assist.Target);
  end;
end;

procedure TAtlasCommentSuggest.UsersAnswered(AGeneration: Integer; const AUsers: TArray<TAtlasTrackerUser>);
var
  mRows: TArray<string>;
  mIndex: Integer;
begin
  // Weitergetippt, geschlossen oder anderes Wort: Die Antwort zählt nicht mehr.
  if (AGeneration <> FGeneration) or (FTrigger.Kind <> TAtlasCommentTriggerKind.Mention) then
  begin
    Exit;
  end;
  FUsers := Copy(AUsers, 0, TAtlasCommentEdit.cMaxSuggestions);
  FIssues := nil;
  SetLength(mRows, Length(FUsers));
  for mIndex := 0 to High(FUsers) do
  begin
    mRows[mIndex] := FEditor.Rules.UserRow(FUsers[mIndex]);
  end;
  ShowRows(TAtlasCommentTriggerKind.Mention, mRows);
end;

procedure TAtlasCommentSuggest.IssuesAnswered(AGeneration: Integer; const AIssues: TArray<TAtlasTrackerIssue>);
var
  mRows: TArray<string>;
  mIndex: Integer;
begin
  if (AGeneration <> FGeneration) or (FTrigger.Kind <> TAtlasCommentTriggerKind.Issue) then
  begin
    Exit;
  end;
  FIssues := Copy(AIssues, 0, TAtlasCommentEdit.cMaxSuggestions);
  FUsers := nil;
  SetLength(mRows, Length(FIssues));
  for mIndex := 0 to High(FIssues) do
  begin
    mRows[mIndex] := FEditor.Rules.IssueRow(FIssues[mIndex]);
  end;
  ShowRows(TAtlasCommentTriggerKind.Issue, mRows);
end;

procedure TAtlasCommentSuggest.ShowRows(AKind: TAtlasCommentTriggerKind; const ARows: TArray<string>);
begin
  FKind := AKind;
  FRows := ARows;
  if Length(FRows) = 0 then
  begin
    FSelected := -1;
    if FList <> nil then
    begin
      FList.Visible := False;
    end;
    Exit;
  end;
  FSelected := 0;
  PlaceList;
end;

procedure TAtlasCommentSuggest.ListClick(Sender: TObject);
begin
  if FList = nil then
  begin
    Exit;
  end;
  Accept(FList.ItemIndex);
  FocusMemo(FEditor.Memo);
end;

procedure TAtlasCommentSuggest.ListSwitched(Sender: TObject);
begin
  if Shown then
  begin
    PlaceList;
  end;
end;

procedure TAtlasCommentSuggest.TimerTick(Sender: TObject);
begin
  FTimer.Enabled := False;
  Request;
end;

procedure TAtlasCommentSuggest.Check;
var
  mTrigger: TAtlasCommentTrigger;
begin
  mTrigger := TriggerAt;
  if mTrigger.Kind = TAtlasCommentTriggerKind.None then
  begin
    Hide;
    Exit;
  end;
  if mTrigger.SameAs(FTrigger) then
  begin
    // Dasselbe Wort an neuer Stelle (Text davor geändert): nur die Lage merken.
    FTrigger := mTrigger;
    Exit;
  end;
  FTrigger := mTrigger;
  Inc(FGeneration);
  FTimer.Enabled := False;
  // Zuletzt geöffnete Issues ("ATL-") brauchen kein Netz: sofort.
  if (FRequestDelay <= 0) or ((mTrigger.Kind = TAtlasCommentTriggerKind.Issue) and
    (mTrigger.Query.Kind = TAtlasIssueSearchKind.Recent)) then
  begin
    Request;
  end
  else
  begin
    FTimer.Interval := Cardinal(FRequestDelay);
    FTimer.Enabled := True;
  end;
end;

/// <summary>Lage des getippten Worts im Memo (Client-Koordinaten); (0, 0), wenn unbekannt.</summary>
function WordPoint(AMemo: TMemo; AStart: Integer): TPoint;
var
  mPos: LRESULT;
begin
  mPos := AMemo.Perform(EM_POSFROMCHAR, WPARAM(AStart), 0);
  if mPos = -1 then
  begin
    Result := Point(0, 0);
  end
  else
  begin
    // LRESULT ist unter Win64 64 Bit breit: erst auf Cardinal kürzen, sonst ERangeError im Debug-Build.
    Result := Point(SmallInt(LoWord(Cardinal(mPos))), SmallInt(HiWord(Cardinal(mPos))));
  end;
end;

procedure TAtlasCommentSuggest.PlaceList;
var
  mForm: TCustomForm;
  mMemo: TMemo;
  mCaret: TPoint;
  mLine, mWidth, mHeight, mLeft, mTop: Integer;
begin
  mMemo := FEditor.FParts.Memo;
  mForm := GetParentForm(FEditor);
  if (mForm = nil) or not mForm.HandleAllocated or not mMemo.HandleAllocated then
  begin
    Exit;
  end;
  if FList = nil then
  begin
    FList := TAtlasCommentSuggestList.Create(FEditor);
    FList.Parent := mForm;
    FList.OnClick := ListClick;
    FList.OnSwitched := ListSwitched;
  end;
  FList.ShowRows(FRows, FUsers, FSelected);
  // Unter dem getippten Wort; passt es nicht, darüber.
  mLine := MulDiv(Abs(mMemo.Font.Size), mMemo.CurrentPPI, cPointsPerInch) +
    MulDiv(cLinePadding, mMemo.CurrentPPI, 96);
  mWidth := MulDiv(cListWidth, mMemo.CurrentPPI, 96);
  mHeight := Min(Length(FRows), TAtlasCommentEdit.cMaxSuggestions) * FList.ItemHeight + cListBorder;
  mCaret := mForm.ScreenToClient(mMemo.ClientToScreen(WordPoint(mMemo, FTrigger.Start)));
  mLeft := Max(0, Min(mCaret.X, mForm.ClientWidth - mWidth));
  mTop := mCaret.Y + mLine;
  if (mTop + mHeight > mForm.ClientHeight) and (mCaret.Y - mHeight - cAboveGap >= 0) then
  begin
    mTop := mCaret.Y - mHeight - cAboveGap;
  end;
  FList.SetBounds(mLeft, mTop, mWidth, mHeight);
  FList.Visible := True;
  FList.BringToFront;
end;

procedure TAtlasCommentSuggest.Hide;
begin
  FTimer.Enabled := False;
  // Antworten auf alte Anfragen verfallen über die Generation.
  Inc(FGeneration);
  FTrigger := TAtlasCommentTrigger.None;
  FRows := nil;
  FUsers := nil;
  FIssues := nil;
  FSelected := -1;
  if FList <> nil then
  begin
    FList.Visible := False;
  end;
end;

procedure TAtlasCommentSuggest.Accept(AIndex: Integer);
var
  mValue, mText: string;
  mCaret: Integer;
  mTrigger: TAtlasCommentTrigger;
begin
  if (AIndex < 0) or (AIndex > High(FRows)) or (FTrigger.Kind = TAtlasCommentTriggerKind.None) then
  begin
    Exit;
  end;
  if FKind = TAtlasCommentTriggerKind.Mention then
  begin
    mValue := FEditor.Rules.MentionText(FUsers[AIndex]);
  end
  else
  begin
    mValue := Trim(FIssues[AIndex].Key);
  end;
  mTrigger := FTrigger;
  Hide;
  mText := FEditor.Rules.Replace(FEditor.Memo.Text, mTrigger, mValue, mCaret);
  FEditor.ApplyEdit(mText, mCaret, 0);
end;

procedure TAtlasCommentSuggest.Move(ADelta: Integer);
begin
  if not Shown then
  begin
    Exit;
  end;
  FSelected := EnsureRange(FSelected + ADelta, 0, High(FRows));
  if (FList <> nil) and FList.Visible then
  begin
    FList.ItemIndex := FSelected;
  end;
end;

function TAtlasCommentSuggest.Shown: Boolean;
begin
  Result := Length(FRows) > 0;
end;

{ TAtlasCommentDraft }

constructor TAtlasCommentDraft.Create(AEditor: TAtlasCommentEditor);
begin
  inherited Create;
  FEditor := AEditor;
  // Zeitgeber und Knopf gehören dem Feld.
  FTimer := TTimer.Create(AEditor);
  FTimer.Enabled := False;
  FTimer.Interval := cDelayMs;
  FTimer.OnTimer := TimerTick;
  AEditor.FParts.DraftButton.OnClick := ButtonClick;
  AEditor.FParts.Audience.OnPicked := AudiencePicked;
end;

destructor TAtlasCommentDraft.Destroy;
begin
  FTimer.Enabled := False;
  FTimer.OnTimer := nil;
  FEditor.FParts.DraftButton.OnClick := nil;
  FEditor.FParts.Audience.OnPicked := nil;
  FInitialText := '';
  FOffered := '';
  inherited;
end;

procedure TAtlasCommentDraft.AudiencePicked(Sender: TObject);
begin
  Restart;
end;

procedure TAtlasCommentDraft.TakeGroup;
begin
  if FOffered <> '' then
  begin
    Exit;
  end;
  if FEditor.FParts.Audience.Source <> nil then
  begin
    FEditor.FParts.Audience.Source.HoldGroup(FGroup);
  end;
  FGroup := Default(TAtlasCommentGroup);
end;

procedure TAtlasCommentDraft.TimerTick(Sender: TObject);
begin
  FTimer.Enabled := False;
  if (FEditor.FAssist = nil) or not Changed then
  begin
    Exit;
  end;
  Keep;
  if not FEditor.FParts.DraftButton.Visible then
  begin
    ShowNote(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorDraftSaved), '');
  end;
end;

procedure TAtlasCommentDraft.ShowNote(const AText, AButton: string);
begin
  FEditor.FParts.DraftNote.Caption := AText;
  FEditor.FParts.DraftButton.Caption := AButton;
  FEditor.FParts.DraftButton.Visible := AButton <> '';
end;

procedure TAtlasCommentDraft.ButtonClick(Sender: TObject);
begin
  if FOffered <> '' then
  begin
    FEditor.SetMemoText(MemoText(FOffered));
    FOffered := '';
    TakeGroup;
    ShowNote('', '');
    Restart;
  end
  else if FRestored then
  begin
    Discard;
    FEditor.SetMemoText(FInitialText);
    FRestored := False;
    if FEditor.FParts.Audience.Source <> nil then
    begin
      FEditor.FParts.Audience.Source.Release;
    end;
    ShowNote('', '');
  end;
  FocusMemo(FEditor.Memo);
end;

procedure TAtlasCommentDraft.Offer;
var
  mText, mWhen: string;
  mSaved: TDateTime;
  mMemo: TMemo;
begin
  mMemo := FEditor.FParts.Memo;
  Reset(mMemo.Text);
  if (FEditor.FAssist = nil) or not FEditor.FEnhanced then
  begin
    Exit;
  end;
  if not FEditor.FAssist.LoadDraft(mText, mSaved) or (Trim(mText) = '') or (MemoText(mText) = mMemo.Text) then
  begin
    Exit;
  end;
  FGroup := FEditor.FAssist.DraftGroup;
  mWhen := FormatDateTime('dd.mm. hh:nn', TTimeZone.Local.ToLocalTime(mSaved), FormatSettings);
  if Trim(mMemo.Text) = '' then
  begin
    // Leeres Feld: der Entwurf gleich darin, mit „Verwerfen“.
    FEditor.SetMemoText(MemoText(mText));
    FRestored := True;
    ShowNote(TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.CommentEditorDraftRestored, [mWhen]),
      TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorDraftDiscard));
  end
  else
  begin
    // Vorgefülltes Feld (Vorlage beim Beenden): Entwurf nur anbieten.
    FOffered := mText;
    ShowNote(TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.CommentEditorDraftOffered, [mWhen]),
      TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorDraftApply));
  end;
end;

procedure TAtlasCommentDraft.Keep;
begin
  FTimer.Enabled := False;
  if (FEditor.FAssist = nil) or not FEditor.FEnhanced or not Changed then
  begin
    Exit;
  end;
  // Leer gemacht heißt: kein Entwurf mehr.
  FEditor.FAssist.SaveDraft(FEditor.Text, FEditor.FParts.Audience.Audience.Group);
end;

procedure TAtlasCommentDraft.Restart;
begin
  if not FEditor.FEnhanced or (FEditor.FAssist = nil) then
  begin
    Exit;
  end;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TAtlasCommentDraft.Discard;
begin
  FTimer.Enabled := False;
  if FEditor.FAssist <> nil then
  begin
    FEditor.FAssist.DeleteDraft;
  end;
end;

procedure TAtlasCommentDraft.Reset(const AInitial: string);
begin
  FInitialText := AInitial;
  FOffered := '';
  FGroup := Default(TAtlasCommentGroup);
  FRestored := False;
  ShowNote('', '');
end;

function TAtlasCommentDraft.Changed: Boolean;
begin
  Result := FEditor.FParts.Memo.Text <> FInitialText;
end;

function TAtlasCommentDraft.Waiting: Boolean;
begin
  Result := FTimer.Enabled;
end;

{ TAtlasCommentPreview }

constructor TAtlasCommentPreview.Create(ABox: TScrollBox);
begin
  inherited Create;
  FBox := ABox;
  FParts := TList<TControl>.Create;
  FColors := TAtlasColors.Light;
  FMono := TFont.Create;
  FMono.Name := 'Consolas';
  FMono.Size := 10;
end;

destructor TAtlasCommentPreview.Destroy;
begin
  // Die Teile gehören dem Kasten und gehen mit ihm.
  FParts.Free;
  FMono.Free;
  FText := '';
  inherited;
end;

procedure TAtlasCommentPreview.SetMono(AValue: TFont);
begin
  FMono.Assign(AValue);
  if FBox.Visible then
  begin
    Build(FText);
  end;
end;

procedure TAtlasCommentPreview.Place(AControl: TControl);
begin
  // Untereinander in der Reihenfolge des Anlegens: alTop ordnet nach Top.
  AControl.Parent := FBox;
  AControl.Align := alTop;
  AControl.AlignWithMargins := True;
  AControl.Top := 1000 * (FParts.Count + 1);
  FParts.Add(AControl);
end;

procedure TAtlasCommentPreview.Clear;
var
  mPart: TControl;
begin
  for mPart in FParts do
  begin
    mPart.Free;
  end;
  FParts.Clear;
end;

procedure TAtlasCommentPreview.ApplyColors(const AColors: TAtlasColors);
begin
  FColors := AColors;
  FBox.Color := ToColor(AColors.Surface);
  FBox.ParentBackground := False;
  if FBox.Visible then
  begin
    Build(FText);
  end;
end;

/// <summary>Bild in der Vorschau: nur als Name.</summary>
function ImageCaption(const ASegment: TAtlasMarkdownSegment): string;
begin
  if ASegment.Image.Text <> '' then
  begin
    Result := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.CommentEditorImage, [ASegment.Image.Text]);
  end
  else
  begin
    Result := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.CommentEditorImage, [ASegment.Image.Url]);
  end;
end;

procedure TAtlasCommentPreview.Build(const AText: string);
var
  mSegment: TAtlasMarkdownSegment;
  mBox: TAtlasIssueDocBox;
  mLabel: TLabel;
begin
  FText := AText;
  FBox.DisableAlign;
  try
    Clear;
    if Trim(AText) = '' then
    begin
      mLabel := TLabel.Create(FBox);
      Place(mLabel);
      mLabel.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorPreviewEmpty);
      mLabel.Font.Color := ToColor(FColors.Muted);
      Exit;
    end;
    if FRules = nil then
    begin
      Exit;
    end;
    for mSegment in FRules.Segments(AText) do
    begin
      if mSegment.Kind = TAtlasMarkdownSegmentKind.Doc then
      begin
        mBox := TAtlasIssueDocBox.Create(FBox);
        Place(mBox);
        mBox.SetDoc(mSegment.Doc, FColors, FMono);
        Continue;
      end;
      mLabel := TLabel.Create(FBox);
      Place(mLabel);
      mLabel.ShowAccelChar := False;
      mLabel.Font.Color := ToColor(FColors.Muted);
      mLabel.Caption := ImageCaption(mSegment);
    end;
  finally
    FBox.EnableAlign;
  end;
end;

{ TAtlasCommentCommands }

constructor TAtlasCommentCommands.Create(AEditor: TAtlasCommentEditor);
begin
  inherited Create;
  FEditor := AEditor;
  // Menü und Tasten gehören dem Feld.
  FMenu := TPopupMenu.Create(AEditor);
  AEditor.Memo.OnKeyDown := MemoKeyDown;
  AEditor.Memo.OnKeyPress := MemoKeyPress;
end;

destructor TAtlasCommentCommands.Destroy;
begin
  FEditor.Memo.OnKeyDown := nil;
  FEditor.Memo.OnKeyPress := nil;
  inherited;
end;

procedure TAtlasCommentCommands.MemoKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mAction: TAtlasCommentKey;
begin
  FSwallowChar := False;
  if FEditor.Rules = nil then
  begin
    Exit;
  end;
  mAction := FEditor.Rules.KeyAction(Key, Shift, FEditor.Enhanced, FEditor.Suggest.Shown);
  // Das Zeichen der Taste (Strg+I = Tab, Strg+Enter = Zeilenvorschub) nicht ins Memo; das Verlassen des Worts
  // bewegt die Schreibmarke trotzdem.
  FSwallowChar := FEditor.Rules.KeySwallows(mAction);
  if FSwallowChar then
  begin
    Key := 0;
  end;
  // Zuletzt: Senden oder Abbrechen kann das Feld schließen.
  Run(mAction);
end;

procedure TAtlasCommentCommands.MemoKeyPress(Sender: TObject; var Key: Char);
begin
  if FSwallowChar then
  begin
    Key := #0;
    FSwallowChar := False;
  end;
end;

/// <summary>Bildschirmpunkt unter der Schreibmarke (für das Menü bei Strg+Leer).</summary>
function CaretScreenPoint(AMemo: TMemo): TPoint;
var
  mCaret: TPoint;
begin
  if not Winapi.Windows.GetCaretPos(mCaret) then
  begin
    mCaret := Point(0, 0);
  end;
  Inc(mCaret.Y, MulDiv(Abs(AMemo.Font.Size), AMemo.CurrentPPI, cPointsPerInch) + cCaretGap);
  Result := AMemo.ClientToScreen(mCaret);
end;

procedure TAtlasCommentCommands.Run(AKey: TAtlasCommentKey);
begin
  case AKey of
    TAtlasCommentKey.None:
      begin
        // Die Taste gehört dem Memo.
      end;
    TAtlasCommentKey.Send:
      begin
        FEditor.Suggest.Hide;
        Fire(FEditor.Events.Send, FEditor);
      end;
    TAtlasCommentKey.Cancel:
      begin
        FEditor.Draft.Keep;
        Fire(FEditor.Events.Cancel, FEditor);
      end;
    TAtlasCommentKey.Up:
      FEditor.Suggest.Move(-1);
    TAtlasCommentKey.Down:
      FEditor.Suggest.Move(1);
    TAtlasCommentKey.PageUp:
      FEditor.Suggest.Move(-TAtlasCommentEdit.cMaxSuggestions);
    TAtlasCommentKey.PageDown:
      FEditor.Suggest.Move(TAtlasCommentEdit.cMaxSuggestions);
    TAtlasCommentKey.Accept:
      FEditor.Suggest.Accept(FEditor.Suggest.Selected);
    TAtlasCommentKey.CloseList, TAtlasCommentKey.LeaveWord:
      FEditor.Suggest.Hide;
    TAtlasCommentKey.Snippets:
      begin
        FEditor.Suggest.Hide;
        PopupSnippets(CaretScreenPoint(FEditor.Memo));
      end;
    TAtlasCommentKey.Bold:
      ApplyStyle(TAtlasCommentStyle.Bold);
    TAtlasCommentKey.Italic:
      ApplyStyle(TAtlasCommentStyle.Italic);
    TAtlasCommentKey.Code:
      ApplyStyle(TAtlasCommentStyle.Code);
  end;
end;

procedure TAtlasCommentCommands.ApplyStyle(AStyle: TAtlasCommentStyle);
var
  mStart, mLength: Integer;
  mText: string;
  mMemo: TMemo;
begin
  mMemo := FEditor.Memo;
  // Das Memo weist bei ReadOnly nur seine eigenen Tasten ab, nicht das Setzen des Textes (#2437).
  if mMemo.ReadOnly or (FEditor.Rules = nil) then
  begin
    Exit;
  end;
  case AStyle of
    TAtlasCommentStyle.Bold:
      mText := FEditor.Rules.ToggleInline(mMemo.Text, mMemo.SelStart, mMemo.SelLength,
        TAtlasCommentEdit.cBoldMarker, mStart, mLength);
    TAtlasCommentStyle.Italic:
      mText := FEditor.Rules.ToggleInline(mMemo.Text, mMemo.SelStart, mMemo.SelLength,
        TAtlasCommentEdit.cItalicMarker, mStart, mLength);
  else
    mText := FEditor.Rules.CodeBlock(mMemo.Text, mMemo.SelStart, mMemo.SelLength, mStart, mLength);
  end;
  FEditor.ApplyEdit(mText, mStart, mLength);
end;

procedure TAtlasCommentCommands.PopupSnippets(const AScreen: TPoint);
var
  mSnippets: TArray<TAtlasCommentSnippet>;
  mItem: TMenuItem;
  mIndex: Integer;
begin
  if (FEditor.Assist = nil) or FEditor.Memo.ReadOnly then
  begin
    Exit;
  end;
  mSnippets := FEditor.Assist.Snippets;
  FMenu.Items.Clear;
  for mIndex := 0 to High(mSnippets) do
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := StringReplace(mSnippets[mIndex].Name, '&', '&&', [rfReplaceAll]);
    mItem.Tag := mIndex;
    mItem.OnClick := MenuClick;
    FMenu.Items.Add(mItem);
  end;
  if Length(mSnippets) = 0 then
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorNoSnippets);
    mItem.Enabled := False;
    FMenu.Items.Add(mItem);
  end;
  FMenu.Popup(AScreen.X, AScreen.Y);
end;

procedure TAtlasCommentCommands.MenuClick(Sender: TObject);
begin
  InsertSnippet(TMenuItem(Sender).Tag);
end;

procedure TAtlasCommentCommands.InsertSnippet(AIndex: Integer);
var
  mSnippets: TArray<TAtlasCommentSnippet>;
  mText: string;
  mSelf: TAtlasCommentCommands;
begin
  if (FEditor.Assist = nil) or FEditor.Memo.ReadOnly then
  begin
    Exit;
  end;
  mSnippets := FEditor.Assist.Snippets;
  if (AIndex < 0) or (AIndex > High(mSnippets)) then
  begin
    Exit;
  end;
  mText := mSnippets[AIndex].Text;
  mSelf := Self;
  // Werte der Platzhalter kommen aus der IDE (Versionsverwaltung im Hintergrund).
  FEditor.Assist.Values(
    procedure(const AValues: TAtlasCommentValues)
    begin
      mSelf.SnippetReady(mText, AValues);
    end);
end;

procedure TAtlasCommentCommands.SnippetReady(const AText: string; const AValues: TAtlasCommentValues);
var
  mText: string;
  mCaret: Integer;
  mMemo: TMemo;
begin
  mMemo := FEditor.Memo;
  if mMemo.ReadOnly or (FEditor.Rules = nil) then
  begin
    Exit;
  end;
  FEditor.Previewing := False;
  mText := FEditor.Rules.Insert(mMemo.Text, mMemo.SelStart, mMemo.SelLength,
    FEditor.Rules.Expand(MemoText(AText), AValues), mCaret);
  FEditor.ApplyEdit(mText, mCaret, 0);
  FocusMemo(mMemo);
end;

procedure TAtlasCommentCommands.Lock(AReadOnly: Boolean; const AReason: string);
begin
  FEditor.Memo.ReadOnly := AReadOnly;
  FLockReason := AReason;
  if AReadOnly then
  begin
    // Eine offene Liste würde ihren Vorschlag sonst noch einsetzen.
    FEditor.Suggest.Hide;
  end;
  UpdateLock;
end;

procedure TAtlasCommentCommands.UpdateLock;
var
  mMemo: TMemo;
begin
  mMemo := FEditor.Memo;
  mMemo.Hint := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorHint);
  if FLockReason <> '' then
  begin
    mMemo.Hint := FLockReason;
  end;
  // Der Grund steht auch am schlichten Feld ohne Hilfen.
  mMemo.ShowHint := FEditor.Enhanced or (FLockReason <> '');
  FEditor.Parts.SnippetButton.Enabled := (FLockReason = '') and not FEditor.Previewing;
  FEditor.Parts.Audience.Enabled := not mMemo.ReadOnly;
end;

{ TAtlasCommentEditor }

/// <summary>Knopf in der Leiste; AWidth in logischen Pixeln (96 dpi).</summary>
function AddBarButton(AOwner: TComponent; ABar: TFlowPanel; AWidth: Integer; const ACaption: string): TButton;
begin
  Result := TButton.Create(AOwner);
  Result.Parent := ABar;
  Result.AlignWithMargins := True;
  Result.Width := Result.ScaleValue(AWidth);
  Result.Caption := ACaption;
end;

/// <summary>Leiste und Knöpfe von AParts nach Hilfen (AEnhanced) und Auswahl der Sichtbarkeit zeigen.</summary>
procedure ShowBarParts(const AParts: TAtlasCommentEditorParts; AEnhanced: Boolean);
begin
  AParts.PreviewButton.Visible := AEnhanced;
  AParts.SnippetButton.Visible := AEnhanced;
  AParts.Bar.Visible := AEnhanced or (AParts.Audience.Source <> nil);
end;

procedure TAtlasCommentEditor.AddBar;
const
  // Breiten der Knöpfe Vorschau und Textbaustein.
  cPreviewWidth = 90;
  cSnippetWidth = 120;
  cDraftWidth = 100;
  /// <summary>Hinweis zum Entwurf auf Höhe der Knopfbeschriftung.</summary>
  cNoteTop = 7;
begin
  FParts.Bar := TFlowPanel.Create(Self);
  FParts.Bar.Parent := Self;
  FParts.Bar.Align := alBottom;
  FParts.Bar.BevelOuter := bvNone;
  FParts.Bar.ShowCaption := False;
  FParts.Bar.AutoWrap := True;
  FParts.Bar.AutoSize := True;
  FParts.PreviewButton := AddBarButton(Self, FParts.Bar, cPreviewWidth,
    TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorPreview));
  FParts.PreviewButton.OnClick := ButtonClick;
  FParts.SnippetButton := AddBarButton(Self, FParts.Bar, cSnippetWidth,
    TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorSnippets));
  FParts.SnippetButton.OnClick := ButtonClick;
  FParts.Audience := TAtlasAudiencePicker.CreateIn(Self, FParts.Bar);
  FParts.DraftNote := TLabel.Create(Self);
  FParts.DraftNote.Parent := FParts.Bar;
  FParts.DraftNote.AlignWithMargins := True;
  FParts.DraftNote.AutoSize := True;
  FParts.DraftNote.Margins.Top := FParts.DraftNote.ScaleValue(cNoteTop);
  FParts.DraftNote.ShowAccelChar := False;
  TAtlasUiTheme.UseFontColor(FParts.DraftNote, clGrayText);
  FParts.DraftNote.Caption := '';
  FParts.DraftButton := AddBarButton(Self, FParts.Bar, cDraftWidth, '');
  FParts.DraftButton.Visible := False;
end;

procedure TAtlasCommentEditor.AddMemo;
begin
  FParts.Memo := TMemo.Create(Self);
  FParts.Memo.Parent := Self;
  FParts.Memo.Align := alClient;
  FParts.Memo.ScrollBars := ssVertical;
  FParts.Memo.WantReturns := True;
  FParts.Memo.WantTabs := False;
  FParts.Memo.OnChange := MemoChange;
  FParts.Preview := TScrollBox.Create(Self);
  FParts.Preview.Parent := Self;
  FParts.Preview.Align := alClient;
  FParts.Preview.Visible := False;
  FParts.Preview.VertScrollBar.Tracking := True;
end;

constructor TAtlasCommentEditor.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
  Caption := '';
  FEnhanced := True;
  AddBar;
  AddMemo;
  FSuggest := TAtlasCommentSuggest.Create(Self);
  FParts.Memo.OnClick := FSuggest.MemoClick;
  FParts.Memo.OnExit := FSuggest.MemoExit;
  FDraft := TAtlasCommentDraft.Create(Self);
  FPreview := TAtlasCommentPreview.Create(FParts.Preview);
  FCommands := TAtlasCommentCommands.Create(Self);
  FCommands.UpdateLock;
end;

destructor TAtlasCommentEditor.Destroy;
begin
  // Nichts darf nach dem Freigeben ankommen: offene Anfragen verwerfen. Den Entwurf sichert der Gastgeber mit
  // Unbind, solange das Fenster lebt; hier nur noch, wenn das Memo sein Fenster hat (ohne Fenster wäre der Text
  // veraltet und könnte den Entwurf löschen).
  if FAssist <> nil then
  begin
    if (FDraft <> nil) and (FParts.Memo <> nil) and FParts.Memo.HandleAllocated then
    begin
      FDraft.Keep;
    end;
    FAssist.Cancel;
    FAssist := nil;
  end;
  // Ereignisse des Memos erreichen die Teile nicht mehr, die gleich freigegeben werden.
  if FParts.Memo <> nil then
  begin
    FParts.Memo.OnChange := nil;
    FParts.Memo.OnClick := nil;
    FParts.Memo.OnExit := nil;
  end;
  FreeAndNil(FCommands);
  FreeAndNil(FSuggest);
  FreeAndNil(FDraft);
  FreeAndNil(FPreview);
  inherited;
end;

procedure TAtlasCommentEditor.SetMemoText(const AText: string);
begin
  FChanging := True;
  try
    FParts.Memo.Text := AText;
  finally
    FChanging := False;
  end;
end;

procedure TAtlasCommentEditor.ApplyEdit(const AText: string; AStart, ALength: Integer);
begin
  SetMemoText(AText);
  FParts.Memo.SelStart := AStart;
  FParts.Memo.SelLength := ALength;
  FDraft.Restart;
end;

procedure TAtlasCommentEditor.SetEnhanced(AValue: Boolean);
begin
  FEnhanced := AValue;
  ShowBarParts(FParts, FEnhanced);
  FCommands.UpdateLock;
  if AValue then
  begin
    Exit;
  end;
  FSuggest.Hide;
  Previewing := False;
  FDraft.ShowNote('', '');
end;

procedure TAtlasCommentEditor.SetRules(const AValue: IAtlasCommentRules);
begin
  FRules := AValue;
  if FPreview <> nil then
  begin
    FPreview.Rules := AValue;
  end;
end;

procedure TAtlasCommentEditor.SetPreviewing(AValue: Boolean);
begin
  if AValue = FPreviewing then
  begin
    Exit;
  end;
  FPreviewing := AValue;
  FSuggest.Hide;
  if AValue then
  begin
    FPreview.Build(Text);
    FParts.PreviewButton.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorEdit);
  end
  else
  begin
    FPreview.Clear;
    FParts.PreviewButton.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorPreview);
  end;
  FParts.Preview.Visible := AValue;
  FParts.Memo.Visible := not AValue;
  FCommands.UpdateLock;
  if not AValue then
  begin
    FocusMemo(FParts.Memo);
  end;
end;

procedure TAtlasCommentEditor.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  // Die Liste liegt auf der Form; geht die zuerst, gibt sie die Liste mit frei.
  if (Operation = opRemove) and (FSuggest <> nil) and (AComponent = FSuggest.FList) then
  begin
    FSuggest.FList := nil;
  end;
end;

procedure TAtlasCommentEditor.MemoChange(Sender: TObject);
begin
  if FChanging then
  begin
    Exit;
  end;
  FDraft.Restart;
  FSuggest.Check;
end;

procedure TAtlasCommentEditor.Bind(const AAssist: IAtlasCommentAssist);
begin
  if FAssist <> nil then
  begin
    Unbind;
  end;
  FAssist := AAssist;
  FDraft.Offer;
end;

procedure TAtlasCommentEditor.BindAudience(const AChoice: IAtlasAudienceChoice);
begin
  FParts.Audience.Bind(AChoice);
  FDraft.TakeGroup;
  ShowBarParts(FParts, FEnhanced);
end;

procedure TAtlasCommentEditor.Unbind;
begin
  FDraft.Keep;
  FSuggest.Hide;
  if FAssist <> nil then
  begin
    FAssist.Cancel;
  end;
  FAssist := nil;
  FDraft.FOffered := '';
  FDraft.FGroup := Default(TAtlasCommentGroup);
  FDraft.ShowNote('', '');
end;

procedure TAtlasCommentEditor.Sent;
begin
  FDraft.Discard;
  FSuggest.Hide;
  Previewing := False;
  SetMemoText('');
  FDraft.Reset('');
end;

procedure TAtlasCommentEditor.SetText(const AText: string);
begin
  FSuggest.Hide;
  SetMemoText(MemoText(AText));
  FDraft.FInitialText := FParts.Memo.Text;
end;

procedure TAtlasCommentEditor.ButtonClick(Sender: TObject);
begin
  if Sender = FParts.PreviewButton then
  begin
    Previewing := not FPreviewing;
  end
  else if Sender = FParts.SnippetButton then
  begin
    FCommands.PopupSnippets(FParts.SnippetButton.ClientToScreen(Point(0, FParts.SnippetButton.Height)));
  end;
end;

function TAtlasCommentEditor.Text: string;
begin
  Result := StringReplace(FParts.Memo.Text, #13#10, #10, [rfReplaceAll]);
end;

end.
