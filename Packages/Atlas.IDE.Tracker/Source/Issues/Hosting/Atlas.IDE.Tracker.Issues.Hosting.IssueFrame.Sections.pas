/// <summary>Abschnitte des gezeigten Issues im Fenster „Atlas-Issue“, abgelegt über TAtlasIssueLayout.</summary>
/// <remarks>
/// Abschnitte des gezeigten Issues im Fenster „Atlas-Issue“ (#1264), abgelegt über TAtlasIssueLayout:
///   Kopf als Karte: Kennung (mit Fortschritt der Checkliste, #1273), Titel, Abzeichen mit den Stimmen (#2457);
///   Zusammenfassung mit KI als Karte (#2462): Stand, offene Fragen, nächster Schritt, Units als Links;
///   Beschreibung als Markdown (Bilder als Vorschau, Kästchen der Checkliste anklickbar, dahinter ihre Tests (#2644),
///   „Punkt hinzufügen …“);
///   Textfelder des Projekts (#3640) je als eigener Abschnitt; Akzeptanzkriterien zum Abhaken und Ergänzen, ihr
///   Fortschritt steht im Kopf („Akzeptanz 1/3“), Kästchen anderer Felder sind nur Anzeige;
///   Kommentare als Karten mit Person (#2455) und Reaktionen (#2457), ältere eingeklappt, der Anker einer Meldung
///   (#1271) hervorgehoben; beschränkte (#2436) mit Schloss, Gruppen und farbigem Rand;
///   Anhänge als Liste; Verknüpfungen als Liste oder als Baum mit Knöpfen zum Anlegen und Verknüpfen (#1279).
/// Die Steuerelemente stehen danach in Content. Was ein Klick bewirkt, entscheidet der Frame; hier nur, welcher
/// Anhang oder welche Verknüpfung gewählt ist, und Bildlauf zum Anker; die Checkliste führt TAtlasIssueTaskTests,
/// Abzeichen, Personen und Reaktionen TAtlasIssueReactionsPart.
/// Sperren mangels Recht (#2437) und „Schreiben abgelehnt“ gelten sofort an den stehenden Steuerelementen (SetLocks):
/// Ein Neubau verlöre den Bildlauf und gäbe einen Knopf frei, dessen Klick noch läuft (Dialog offen).
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Sections;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.StdCtrls,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.DocBox,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Types,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Layout,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TaskTests,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Reactions,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Baut den Inhalt eines Issues in den Bildlauf; Links aus Beschreibung und Kommentaren gehen an
  /// AOnLink. Gehört AOwner; der Inhalt entsteht später und wird deshalb vor ihr freigegeben.</summary>
  TAtlasIssueSections = class(TComponent)
  private
    FLayout: TAtlasIssueLayout;
    FOnLink: TProc<string>;
    FOnFieldTask: TProc<string, Integer>;
    FContent: TAtlasIssueFrameContent;
    /// <summary>Zustand und Schalter des laufenden bzw. letzten Build.</summary>
    FState: TAtlasIssueViewState;
    FFlags: TAtlasIssueFlags;
    FRules: IAtlasIssueViewRules;
    FTaskTests: TAtlasIssueTaskTests;
    /// <summary>Stimmen im Kopf, Personen und Reaktionen der Kommentare.</summary>
    FReactions: TAtlasIssueReactionsPart;
    /// <summary>Doku-Feld für ASegment anlegen.</summary>
    function AddDocBox(const ASegment: TAtlasMarkdownSegment): TAtlasIssueDocBox;
    /// <summary>Bild für ASegment anlegen.</summary>
    procedure AddImage(const ASegment: TAtlasMarkdownSegment);
    /// <summary>Markdown AText als Doku und Bilder anlegen; anklickbare Kästchen gehören zum Textfeld AField, '' =
    /// zur Beschreibung.</summary>
    procedure AddMarkdown(const AText: string; ATasks: TAtlasMarkdownTasks; const AField: string = '');
    /// <summary>Klick in einer Fläche des Textfelds AField: Kästchen an FOnFieldTask, sonst wie jeder Link.</summary>
    function FieldLink(const AField: string): TProc<string>;
    /// <summary>Kopf als Karte mit Fortschritt AProgress der Checkliste und AAcceptance der Akzeptanzkriterien
    /// anlegen.</summary>
    procedure AddHeader(const AProgress, AAcceptance: TAtlasChecklistProgress);
    /// <summary>Kennung im Kopf mit beiden Fortschritten und ihrem Tooltip.</summary>
    function AddKey(const AProgress, AAcceptance: TAtlasChecklistProgress): TLabel;
    /// <summary>Textfelder AFields (#3640), je ein Abschnitt.</summary>
    procedure AddTextFields(const AFields: TArray<TAtlasIssueTextSection>);
    /// <summary>Karte der Zusammenfassung (#2462), wenn sie zum gezeigten Issue gehört.</summary>
    procedure AddSummary;
    /// <summary>Text der Zusammenfassung AShown anlegen; veraltet mit Hinweis.</summary>
    procedure AddSummaryText(const AShown: TAtlasIssueSummaryShown);
    /// <summary>Beschreibung mit Fortschritt AProgress anlegen.</summary>
    procedure AddDescription(const AProgress: TAtlasChecklistProgress);
    /// <summary>Hinweis auf ACollapsed ältere Kommentare anlegen.</summary>
    procedure AddOlder(ACollapsed: Integer);
    /// <summary>Kommentare anlegen.</summary>
    procedure AddComments;
    /// <summary>Anhänge anlegen.</summary>
    procedure AddAttachments;
    /// <summary>Liste der Verknüpfungen anlegen.</summary>
    procedure AddLinkList;
    /// <summary>Werkzeuge der Verknüpfungen anlegen.</summary>
    procedure AddLinkTools;
    /// <summary>Baum der Verknüpfungen anlegen.</summary>
    procedure AddLinkTree;
    /// <summary>Ganze Höhe des Baums statt eigener Bildlaufleiste: die Vorschau rollt als Ganzes.</summary>
    procedure FitLinkTree;
    /// <summary>Knoten aufgeklappt: Höhe des Baums anpassen.</summary>
    procedure LinkTreeExpanded(Sender: TObject; Node: TTreeNode);
    /// <summary>Enter in Anhängen und Verknüpfungsbaum: wie Klick.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Inhalt leeren.</summary>
    procedure ClearContent;
    /// <summary>Alle Abschnitte des Issues in FState.</summary>
    procedure BuildDetails;
  public
    /// <summary>Teile gehören AOwner und liegen in ABox; Klicks gehen an AOnClick.</summary>
    constructor Create(AOwner: TComponent; ABox: TScrollBox; AOnClick: TNotifyEvent;
      const AOnLink: TProc<string>); reintroduce;
    destructor Destroy; override;
    /// <summary>Bisherigen Inhalt freigeben und zu AState neu bauen (ohne Details leer). Liegt der Anker bei den
    /// eingeklappten Kommentaren, klappen sie auf (AState.CommentsExpanded). Ergebnis: Adressen der Bilder, die
    /// geladen werden sollen. AKeepImages: Geladene Bilder bleiben stehen, und ohne neues Bild ist nichts zu laden.
    /// </summary>
    function Build(var AState: TAtlasIssueViewState; AFlags: TAtlasIssueFlags; AKeepImages: Boolean): TArray<string>;
    /// <summary>Sperren ALocks (#2437) und ChecklistReadOnly aus AFlags zeigen, ohne neu zu bauen.</summary>
    procedure SetLocks(const ALocks: TAtlasIssueLocks; AFlags: TAtlasIssueFlags);
    /// <summary>Bild zu AUrl ist geladen (übernimmt AGraphic); nil = bleibt als Link.</summary>
    procedure SetImage(const AUrl: string; AGraphic: TGraphic);
    /// <summary>Gewählte Verknüpfung in der Liste (APart = Link) bzw. im Baum (LinkTree; Gruppen zählen nicht).
    /// </summary>
    function SelectedLink(APart: TAtlasIssuePart; out ALink: TAtlasTrackerLink): Boolean;
    /// <summary>Gewählter Anhang AAttachment; False ohne.</summary>
    function SelectedAttachment(out AAttachment: TAtlasTrackerAttachment): Boolean;
    /// <summary>Kopf des hervorgehobenen Kommentars oben ins Bild; True, wenn er der gesuchte ist (nicht nur der
    /// letzte als Ersatz): Dann hat der Anker seinen Zweck erfüllt.</summary>
    function RevealAnchor: Boolean;
    /// <summary>Textfeld zur Zeile „Punkt hinzufügen …“ ASender (#3640); '' ohne.</summary>
    function FieldOf(ASender: TObject): string;
    /// <summary>Kästchen N im Textfeld mit diesem Namen angeklickt (#3640).</summary>
    property OnFieldTask: TProc<string, Integer> read FOnFieldTask write FOnFieldTask;
    /// <summary>Inhalt des gezeigten Issues.</summary>
    property Content: TAtlasIssueFrameContent read FContent;
    /// <summary>Ablage.</summary>
    property Layout: TAtlasIssueLayout read FLayout;
    /// <summary>Entscheidungen der Ansicht; ohne baut Build keinen Inhalt.</summary>
    property Rules: IAtlasIssueViewRules read FRules write FRules;
    /// <summary>Checkliste der Beschreibung mit ihren Tests (#2644).</summary>
    property TaskTests: TAtlasIssueTaskTests read FTaskTests;
    /// <summary>Stimmen im Kopf, Personen und Reaktionen der Kommentare (#2455, #2457).</summary>
    property Reactions: TAtlasIssueReactionsPart read FReactions;
  end;

implementation

uses
  System.Generics.Collections,
  System.UITypes,
  Atlas.Vcl.Controls.ListView.Rows,
  Winapi.Windows,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Tags,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Contract.AiSummary;

const
  /// <summary>Deckkraft der Schrift über der Fläche für den Kopf und die Kommentarkarten.</summary>
  cHeadFill = 0.07;
  cCardFill = 0.04;
  /// <summary>Titel im Kopf: Schrifthöhe in Zehnteln der Fensterschrift.</summary>
  cTitleScale = 13;
  cTitleScaleBase = 10;
  /// <summary>Leiste über dem Baum und Mindestbreiten ihrer Knöpfe bei 96 dpi.</summary>
  cLinkToolsHeight = 30;
  cSubtaskWidth = 120;
  cLinkWidth = 100;
  /// <summary>Zeilen über die Einträge hinaus: Spaltenköpfe und Rand.</summary>
  cListExtraRows = 2;
  cKiloByte = 1024;

function SizeText(ASize: Int64): string;
begin
  Result := '–';
  if ASize >= 0 then
  begin
    Result := FormatFloat('#,##0.0', ASize / cKiloByte, FormatSettings) + ' KB';
  end;
end;

function RelationText(const ALink: TAtlasTrackerLink): string;
begin
  Result := ALink.Relation;
  if ALink.Relation = cGitHubRelationMentioned then
  begin
    Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewRelationMentioned);
  end
  else if ALink.Relation = cGitHubRelationPull then
  begin
    Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewRelationPull);
  end;
end;

{ TAtlasIssueSections }

constructor TAtlasIssueSections.Create(AOwner: TComponent; ABox: TScrollBox; AOnClick: TNotifyEvent;
  const AOnLink: TProc<string>);
begin
  inherited Create(AOwner);
  FLayout := TAtlasIssueLayout.Create(AOwner, ABox, AOnClick);
  FTaskTests := TAtlasIssueTaskTests.Create(Self, FLayout);
  FReactions := TAtlasIssueReactionsPart.Create(Self, FLayout);
  FOnLink := AOnLink;
  FContent.Images := TList<TAtlasIssueImageBox>.Create;
  FContent.Docs := TList<TAtlasIssueDocBox>.Create;
  FContent.AnchorComment := -1;
  FState.Details := TAtlasTrackerDetails.Empty;
end;

destructor TAtlasIssueSections.Destroy;
begin
  FContent.Images.Free;
  FContent.Docs.Free;
  FLayout.Free;
  FOnLink := nil;
  FOnFieldTask := nil;
  FRules := nil;
  inherited;
end;

procedure TAtlasIssueSections.ClearContent;
var
  mImages: TList<TAtlasIssueImageBox>;
  mDocs: TList<TAtlasIssueDocBox>;
begin
  // Vor der Ablage: Sie fragt ihre Leisten nach dem Fokus.
  FReactions.Clear;
  FLayout.Clear;
  FTaskTests.Clear;
  mImages := FContent.Images;
  mDocs := FContent.Docs;
  mImages.Clear;
  mDocs.Clear;
  FContent := Default(TAtlasIssueFrameContent);
  FContent.Images := mImages;
  FContent.Docs := mDocs;
  FContent.AnchorComment := -1;
end;

/// <summary>Doku-Fläche; Klick auf einen Link geht an FOnLink.</summary>
function TAtlasIssueSections.AddDocBox(const ASegment: TAtlasMarkdownSegment): TAtlasIssueDocBox;
begin
  Result := TAtlasIssueDocBox.Create(FLayout.Owner);
  FLayout.Place(Result);
  Result.SetDoc(ASegment.Doc, FLayout.ContentColors, FLayout.Mono);
  Result.OnLink := FOnLink;
  Result.Rules := FRules;
  FContent.Docs.Add(Result);
end;

/// <summary>Bild als Vorschau; relative Namen (YouTrack) sind Anhänge.</summary>
procedure TAtlasIssueSections.AddImage(const ASegment: TAtlasMarkdownSegment);
var
  mImage: TAtlasIssueImageBox;
begin
  mImage := TAtlasIssueImageBox.Create(FLayout.Owner);
  FLayout.Place(mImage);
  mImage.Url := FRules.ImageUrl(FState.Details, ASegment.Image.Url);
  mImage.Alt := ASegment.Image.Text;
  if mImage.Alt = '' then
  begin
    mImage.Alt := ASegment.Image.Url;
  end;
  mImage.Colors := FLayout.ContentColors;
  mImage.Tag := cAtlasIssuePartTag + Ord(TAtlasIssuePart.Image);
  mImage.OnEnlarge := FLayout.OnClick;
  FContent.Images.Add(mImage);
end;

function TAtlasIssueSections.FieldLink(const AField: string): TProc<string>;
var
  mField: string;
begin
  mField := AField;
  Result :=
    procedure(AUrl: string)
    var
      mTask: Integer;
    begin
      if FRules.TaskIndexOf(AUrl, mTask) then
      begin
        if Assigned(FOnFieldTask) then
        begin
          FOnFieldTask(mField, mTask);
        end;
      end
      else if Assigned(FOnLink) then
      begin
        FOnLink(AUrl);
      end;
    end;
end;

procedure TAtlasIssueSections.AddMarkdown(const AText: string; ATasks: TAtlasMarkdownTasks; const AField: string);
var
  mSegment: TAtlasMarkdownSegment;
  mSegments: TArray<TAtlasMarkdownSegment>;
  mDoc: TAtlasIssueDocBox;
begin
  mSegments := FRules.Segments(AText, ATasks);
  if (ATasks = TAtlasMarkdownTasks.Clickable) and (AField = '') then
  begin
    mSegments := FRules.TaskTests(mSegments, FTaskTests.Shown.Report,
      TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsNone));
  end;
  for mSegment in mSegments do
  begin
    if mSegment.Kind <> TAtlasMarkdownSegmentKind.Doc then
    begin
      AddImage(mSegment);
    end
    else
    begin
      mDoc := AddDocBox(mSegment);
      if AField <> '' then
      begin
        mDoc.OnLink := FieldLink(AField);
        FTaskTests.PrepareField(mDoc);
      end
      else if ATasks = TAtlasMarkdownTasks.Clickable then
      begin
        FTaskTests.Prepare(mDoc);
      end;
    end;
  end;
end;

/// <summary>Tag-Zeile (#3803) zu ADetails ablegen; nil, wenn sie aus ist oder nur zu lesen und leer.</summary>
function NewTagRow(ALayout: TAtlasIssueLayout; const ADetails: TAtlasTrackerDetails;
  AFlags: TAtlasIssueFlags): TAtlasIssueTagBar;
var
  mReadOnly: Boolean;
begin
  Result := nil;
  mReadOnly := TAtlasIssueFlag.TagsReadOnly in AFlags;
  if not (TAtlasIssueFlag.Tags in AFlags) or (mReadOnly and (ADetails.Tags = nil)) then
  begin
    Exit;
  end;
  Result := TAtlasIssueTagBar.Create(ALayout.Owner);
  ALayout.Place(Result);
  Result.Tag := cAtlasIssuePartTag + Ord(TAtlasIssuePart.Tags);
  Result.OnClick := ALayout.OnClick;
  Result.Busy := TAtlasIssueFlag.TagsBusy in AFlags;
  Result.ShowTags(ADetails.Tags, mReadOnly, ALayout.ContentColors);
end;

function TAtlasIssueSections.AddKey(const AProgress, AAcceptance: TAtlasChecklistProgress): TLabel;
var
  mText, mHint: string;
begin
  mText := FState.Details.Key;
  mHint := '';
  if AProgress.Text <> '' then
  begin
    mText := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueChecklistStatusLine, [mText, AProgress.Text]);
    mHint := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueChecklistProgress, [AProgress.Done, AProgress.Total]);
  end;
  if AAcceptance.Text <> '' then
  begin
    mText := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueChecklistStatusLine, [mText,
      TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueAcceptanceShort, [AAcceptance.Text])]);
    if mHint <> '' then
    begin
      mHint := mHint + sLineBreak;
    end;
    mHint := mHint + TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueAcceptanceProgress,
      [AAcceptance.Done, AAcceptance.Total]);
  end;
  Result := FLayout.AddText(mText, False);
  Result.Hint := mHint;
  Result.ShowHint := mHint <> '';
  Result.Font.Name := FLayout.Mono.Name;
  Result.Font.Color := TColor(FLayout.Colors.Muted);
end;

/// <summary>Kennung (mit Fortschritt der Checkliste, #1273, und der Akzeptanzkriterien, #3640), Titel und
/// Abzeichen.</summary>
procedure TAtlasIssueSections.AddHeader(const AProgress, AAcceptance: TAtlasChecklistProgress);
begin
  FContent.Head := FLayout.BeginCard(cHeadFill);
  FContent.ProgressText := AProgress.Text;
  FContent.AcceptanceText := AAcceptance.Text;
  FContent.KeyLabel := AddKey(AProgress, AAcceptance);
  FContent.TitleLabel := FLayout.AddLinkText(FState.Details.Title, TAtlasIssuePart.Title);
  FContent.TitleLabel.Font.Style := [fsBold];
  FContent.TitleLabel.Font.Color := TColor(FLayout.Colors.Text);
  FContent.TitleLabel.Font.Height := MulDiv(FLayout.Box.Font.Height, cTitleScale, cTitleScaleBase);
  FContent.Badges := FReactions.AddBadges(FRules, TAtlasIssueFlag.Tags in FFlags);
  FContent.Tags := NewTagRow(FLayout, FState.Details, FFlags);
  FLayout.EndCard;
end;

procedure TAtlasIssueSections.AddSummary;
var
  mShown: TAtlasIssueSummaryShown;
begin
  mShown := FState.Summary;
  if (mShown.Kind = TAtlasIssueSummaryKind.None) or not SameText(mShown.Key, FState.Details.Key) then
  begin
    Exit;
  end;
  FLayout.BeginCard(cCardFill);
  FLayout.AddText(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryTitle), True);
  case mShown.Kind of
    TAtlasIssueSummaryKind.Running:
      FLayout.AddMuted(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueSummaryRunning, [mShown.Text]), False);
    TAtlasIssueSummaryKind.Failed:
      begin
        FLayout.AddMuted(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueSummaryFailed, [mShown.Text]), False);
        FLayout.AddLinkText(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryAgain), TAtlasIssuePart.SummaryAgain);
      end;
    TAtlasIssueSummaryKind.Ready:
      AddSummaryText(mShown);
    TAtlasIssueSummaryKind.None:
      begin
        // Oben schon ausgeschlossen.
      end;
  end;
  FLayout.EndCard;
end;

/// <summary>Stand, offene Fragen, nächster Schritt und Units; veraltet mit Hinweis, „Als Kommentar übernehmen“
/// nur mit Schreibrecht.</summary>
procedure TAtlasIssueSections.AddSummaryText(const AShown: TAtlasIssueSummaryShown);
var
  mQuestion: TAtlasIssueSummaryQuestion;
  mUnit: TAtlasIssueSummaryUnit;
  mLink: TLabel;
  mLine: string;
begin
  if AShown.Stale then
  begin
    FLayout.AddMuted(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryStale), True);
    FLayout.AddLinkText(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryAgain), TAtlasIssuePart.SummaryAgain);
  end;
  FLayout.AddText(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryStatus), True);
  FLayout.AddText(AShown.Summary.Status, False);
  FLayout.AddText(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryQuestions), True);
  if Length(AShown.Summary.Questions) = 0 then
  begin
    FLayout.AddMuted(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryNoQuestions), False);
  end;
  for mQuestion in AShown.Summary.Questions do
  begin
    mLine := '• ' + mQuestion.Question;
    if mQuestion.Who <> '' then
    begin
      mLine := mLine + ' (' + mQuestion.Who + ')';
    end;
    FLayout.AddText(mLine, False);
  end;
  if AShown.Summary.NextStep <> '' then
  begin
    FLayout.AddText(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryNextStep), True);
    FLayout.AddText(AShown.Summary.NextStep, False);
  end;
  if Length(AShown.Units) > 0 then
  begin
    FLayout.AddText(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryUnits), True);
  end;
  for mUnit in AShown.Units do
  begin
    // Der Pfad steht im Hint: Klick öffnet ihn im Editor.
    mLink := FLayout.AddLinkText(mUnit.Name, TAtlasIssuePart.SummaryUnit);
    mLink.Hint := mUnit.Path;
    mLink.ShowHint := True;
  end;
  if TAtlasIssueFlag.CanWrite in FFlags then
  begin
    FContent.SummaryComment := FLayout.AddLinkText(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryAsComment),
      TAtlasIssuePart.SummaryComment);
  end;
end;

/// <summary>Beschreibung; mit issues.preview.checklists aus die Aufgabenlisten als Text wie geschrieben.</summary>
procedure TAtlasIssueSections.AddDescription(const AProgress: TAtlasChecklistProgress);
var
  mTasks: TAtlasMarkdownTasks;
begin
  mTasks := TAtlasMarkdownTasks.Plain;
  if TAtlasIssueFlag.Checklists in FFlags then
  begin
    mTasks := TAtlasMarkdownTasks.Clickable;
  end;
  FLayout.AddSection(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewDescription));
  if Trim(FState.Details.Description) = '' then
  begin
    FLayout.AddMuted(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewNoDescription), False);
  end
  else
  begin
    AddMarkdown(FState.Details.Description, mTasks);
  end;
  if TAtlasIssueFlag.Checklists in FFlags then
  begin
    FContent.TaskBox := FTaskTests.Box;
    FContent.Covered := FTaskTests.AddLines;
  end;
  if AProgress.Any then
  begin
    FContent.AddTask := FLayout.AddLinkText(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistAdd),
      TAtlasIssuePart.AddTask);
  end;
end;

/// <summary>Textfelder; ohne issues.preview.checklists stehen ihre Listen da wie geschrieben.</summary>
procedure TAtlasIssueSections.AddTextFields(const AFields: TArray<TAtlasIssueTextSection>);
var
  mField: TAtlasIssueTextSection;
  mLine: TAtlasIssueFieldTaskLink;
begin
  for mField in AFields do
  begin
    FLayout.AddSection(mField.Name);
    if not (TAtlasIssueFlag.Checklists in FFlags) then
    begin
      AddMarkdown(mField.Text, TAtlasMarkdownTasks.Plain);
    end
    else if not mField.Acceptance then
    begin
      AddMarkdown(mField.Text, TAtlasMarkdownTasks.Boxes);
    end
    else
    begin
      AddMarkdown(mField.Text, TAtlasMarkdownTasks.Clickable, mField.Name);
      if FRules.ChecklistProgress(mField.Text).Any then
      begin
        mLine.Field := mField.Name;
        mLine.Link := FLayout.AddLinkText(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistAdd),
          TAtlasIssuePart.AddFieldTask);
        FContent.FieldTasks := FContent.FieldTasks + [mLine];
      end;
    end;
  end;
  FContent.AcceptanceBox := FTaskTests.AcceptanceBox;
end;

function TAtlasIssueSections.FieldOf(ASender: TObject): string;
var
  mLine: TAtlasIssueFieldTaskLink;
begin
  Result := '';
  for mLine in FContent.FieldTasks do
  begin
    if mLine.Link = ASender then
    begin
      Result := mLine.Field;
    end;
  end;
end;

/// <summary>„n ältere Kommentare“, wenn welche eingeklappt sind.</summary>
procedure TAtlasIssueSections.AddOlder(ACollapsed: Integer);
var
  mText: string;
begin
  if ACollapsed <= 0 then
  begin
    Exit;
  end;
  if ACollapsed = 1 then
  begin
    mText := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewOlderComment);
  end
  else
  begin
    mText := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssuePreviewOlderComments, [ACollapsed]);
  end;
  FContent.Older := FLayout.AddLinkText(mText, TAtlasIssuePart.Older);
end;

/// <summary>Kommentare: neueste unten, ältere eingeklappt; Checklisten darin nur als Kästchen.</summary>
procedure TAtlasIssueSections.AddComments;
var
  mComments: TArray<TAtlasTrackerComment>;
  mCard: TAtlasIssueCard;
  mIndex, mCollapsed, mAnchor: Integer;
  mTasks: TAtlasMarkdownTasks;
  mHead: TControl;
begin
  mTasks := TAtlasMarkdownTasks.Plain;
  if TAtlasIssueFlag.Checklists in FFlags then
  begin
    mTasks := TAtlasMarkdownTasks.Boxes;
  end;
  mComments := FState.Details.Comments;
  if FState.CommentsOff then
  begin
    FLayout.AddMuted(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewCommentsOff), False);
    Exit;
  end;
  if Length(mComments) = 0 then
  begin
    Exit;
  end;
  FLayout.AddSection(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssuePreviewComments, [Length(mComments)]));
  mAnchor := FRules.CommentAt(mComments, FState.MarkedAnchor);
  // Der neue Kommentar einer Meldung liegt bei den eingeklappten: aufklappen.
  if (mAnchor >= 0) and
    (mAnchor < FRules.CollapsedComments(Length(mComments), FState.CommentsExpanded)) then
  begin
    FState.CommentsExpanded := True;
  end;
  mCollapsed := FRules.CollapsedComments(Length(mComments), FState.CommentsExpanded);
  AddOlder(mCollapsed);
  for mIndex := mCollapsed to High(mComments) do
  begin
    mCard := FLayout.BeginCard(cCardFill);
    if mComments[mIndex].Visibility.Limited then
    begin
      mCard.SetEdge(FLayout.Colors.Warn);
    end;
    mHead := FReactions.AddCommentHead(mComments[mIndex], mIndex = mAnchor);
    if mIndex = mAnchor then
    begin
      FContent.AnchorHead := mHead;
      FContent.AnchorComment := mIndex;
    end;
    AddMarkdown(mComments[mIndex].Text, mTasks);
    FReactions.AddReactions(mComments[mIndex]);
    FLayout.EndCard;
  end;
end;

/// <summary>Anhänge: Name und Größe; Doppelklick öffnet.</summary>
procedure TAtlasIssueSections.AddAttachments;
var
  mAttachment: TAtlasTrackerAttachment;
  mItem: TListItem;
  mList: TListView;
  mAttachments: TArray<TAtlasTrackerAttachment>;
begin
  mAttachments := FState.Details.Attachments;
  if Length(mAttachments) = 0 then
  begin
    Exit;
  end;
  FLayout.AddSection(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssuePreviewAttachments, [Length(mAttachments)]));
  mList := FLayout.AddList(TArray<string>.Create(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewColumnName),
    TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewColumnSize)), TAtlasIssuePart.Attachment);
  mList.Items.BeginUpdate;
  try
    for mAttachment in mAttachments do
    begin
      mItem := mList.Items.Add;
      mItem.Caption := mAttachment.Name;
      mItem.SubItems.Add(SizeText(mAttachment.Size));
    end;
  finally
    mList.Items.EndUpdate;
  end;
  mList.Height := FLayout.RowsHeight(Length(mAttachments) + cListExtraRows);
  mList.OnDblClick := FLayout.OnClick;
  mList.OnKeyDown := ListKeyDown;
  FContent.Attachments := mList;
end;

/// <summary>Verknüpfte Issues als Liste: Klick öffnet sie im selben Fenster (bzw. im Browser).</summary>
procedure TAtlasIssueSections.AddLinkList;
var
  mLink: TAtlasTrackerLink;
  mItem: TListItem;
  mList: TListView;
  mLinks: TArray<TAtlasTrackerLink>;
begin
  mLinks := FState.Details.Links;
  if Length(mLinks) = 0 then
  begin
    Exit;
  end;
  FLayout.AddSection(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssuePreviewLinks, [Length(mLinks)]));
  mList := FLayout.AddList(TArray<string>.Create(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewColumnKey),
    TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewColumnTitle),
    TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewColumnRelation)), TAtlasIssuePart.Link);
  mList.Items.BeginUpdate;
  try
    for mLink in mLinks do
    begin
      mItem := mList.Items.Add;
      mItem.Caption := mLink.Key;
      mItem.SubItems.Add(mLink.Title);
      mItem.SubItems.Add(RelationText(mLink));
    end;
  finally
    mList.Items.EndUpdate;
  end;
  mList.Height := FLayout.RowsHeight(Length(mLinks) + cListExtraRows);
  mList.OnClick := FLayout.OnClick;
  FContent.Links := mList;
end;

/// <summary>[Unteraufgabe anlegen …] [Verknüpfen …] über dem Baum (#1279).</summary>
procedure TAtlasIssueSections.AddLinkTools;
var
  mTools: TPanel;
begin
  mTools := TPanel.Create(FLayout.Owner);
  FLayout.Place(mTools);
  mTools.BevelOuter := bvNone;
  mTools.ShowCaption := False;
  mTools.Height := FLayout.Scaled(cLinkToolsHeight);
  FContent.CreateSubtask := FLayout.AddButton(mTools, TAtlasIssueTextId.IssueLinksCreateSubtask, cSubtaskWidth,
    TAtlasIssuePart.CreateSubtask);
  FContent.AddLink := FLayout.AddButton(mTools, TAtlasIssueTextId.IssueLinksAddLink, cLinkWidth,
    TAtlasIssuePart.AddLink);
end;

procedure TAtlasIssueSections.FitLinkTree;
var
  mNode: TTreeNode;
  mRows: Integer;
begin
  if FContent.LinkTree = nil then
  begin
    Exit;
  end;
  mRows := 0;
  mNode := FContent.LinkTree.Items.GetFirstNode;
  while mNode <> nil do
  begin
    Inc(mRows);
    if mNode.Expanded then
    begin
      Inc(mRows, mNode.Count);
    end;
    mNode := mNode.getNextSibling;
  end;
  FContent.LinkTree.Height := FLayout.RowsHeight(mRows + 1);
end;

/// <summary>Verknüpfungen als Baum (#1279); mit CanWriteLinks die Knöpfe darüber.</summary>
procedure TAtlasIssueSections.AddLinkTree;
var
  mHasGroups: Boolean;
  mTree: TTreeView;
  mWrite: Boolean;
begin
  mHasGroups := TAtlasIssueLinkText.HasGroups(FRules, FState.Details.Links);
  mWrite := TAtlasIssueFlag.CanWriteLinks in FFlags;
  if not mHasGroups and not mWrite then
  begin
    Exit;
  end;
  FLayout.AddSection(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueLinksCaption, [Length(FState.Details.Links)]));
  if mWrite then
  begin
    AddLinkTools;
  end;
  if not mHasGroups then
  begin
    Exit;
  end;
  mTree := TTreeView.Create(FLayout.Owner);
  FLayout.Place(mTree);
  mTree.ReadOnly := True;
  mTree.RowSelect := True;
  mTree.HideSelection := False;
  mTree.ShowHint := True;
  mTree.Color := TColor(FLayout.Colors.Surface);
  mTree.Font.Color := TColor(FLayout.Colors.Text);
  FContent.LinkTree := mTree;
  TAtlasIssueLinkText.FillTree(FRules, mTree, FState.Details.Links, FContent.TreeLinks);
  mTree.Tag := cAtlasIssuePartTag + Ord(TAtlasIssuePart.LinkTree);
  mTree.OnClick := FLayout.OnClick;
  mTree.OnKeyDown := ListKeyDown;
  mTree.OnExpanded := LinkTreeExpanded;
  mTree.OnCollapsed := LinkTreeExpanded;
  FitLinkTree;
end;

procedure TAtlasIssueSections.LinkTreeExpanded(Sender: TObject; Node: TTreeNode);
begin
  FitLinkTree;
end;

procedure TAtlasIssueSections.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    FLayout.OnClick(Sender);
    Key := 0;
  end;
end;

/// <summary>AVisible an ALabel, wenn es das gibt.</summary>
procedure ShowLabel(ALabel: TLabel; AVisible: Boolean);
begin
  if ALabel <> nil then
  begin
    ALabel.Visible := AVisible;
  end;
end;

/// <summary>Sperren ALocks und „nur lesend“ (AFlags) an den stehenden Steuerelementen von ASections zeigen.</summary>
procedure ApplyLocks(ASections: TAtlasIssueSections; const ALocks: TAtlasIssueLocks; AFlags: TAtlasIssueFlags);
var
  mContent: TAtlasIssueFrameContent;
  mLayout: TAtlasIssueLayout;
  mDenied: Boolean;
  mLine: TAtlasIssueFieldTaskLink;
begin
  mContent := ASections.Content;
  mLayout := ASections.Layout;
  // Kann der Anbieter nicht schreiben oder hat er abgelehnt, fehlen die Zeilen zum Ändern; mangels Recht stehen sie
  // gesperrt da und sagen, warum.
  mDenied := TAtlasIssueFlag.ChecklistReadOnly in AFlags;
  ASections.TaskTests.SetLock(mDenied or (ALocks.Edit <> ''), ALocks.Edit);
  ShowLabel(mContent.AddTask, not mDenied);
  ShowLabel(mContent.Covered, not mDenied);
  mLayout.LockLink(mContent.AddTask, ALocks.Edit);
  mLayout.LockLink(mContent.Covered, ALocks.Edit);
  for mLine in mContent.FieldTasks do
  begin
    ShowLabel(mLine.Link, not mDenied);
    mLayout.LockLink(mLine.Link, ALocks.Edit);
  end;
  mLayout.LockLink(mContent.SummaryComment, ALocks.Comment);
  mLayout.LockButton(mContent.CreateSubtask, cSubtaskWidth, ALocks.Subtask);
  mLayout.LockButton(mContent.AddLink, cLinkWidth, ALocks.Links);
end;

/// <summary>Bilder der Flächen AImages je Adresse nach AKept, das sie besitzt; nil = noch nicht geladen.</summary>
procedure KeepImages(AImages: TList<TAtlasIssueImageBox>; AKept: TObjectDictionary<string, TGraphic>);
var
  mImage: TAtlasIssueImageBox;
begin
  for mImage in AImages do
  begin
    if not AKept.ContainsKey(mImage.Url) then
    begin
      AKept.Add(mImage.Url, mImage.TakeGraphic);
    end;
  end;
end;

/// <summary>Bilder aus AKept in die neuen Flächen von ASections; die Adressen bleiben in AKept.</summary>
procedure RestoreImages(ASections: TAtlasIssueSections; AKept: TObjectDictionary<string, TGraphic>);
var
  mUrl: string;
  mGraphic: TGraphic;
begin
  for mUrl in AKept.Keys.ToArray do
  begin
    // SetImage übernimmt das Bild und gibt es frei, wenn keine Fläche es mehr zeigt.
    mGraphic := AKept.ExtractPair(mUrl).Value;
    AKept.Add(mUrl, nil);
    ASections.SetImage(mUrl, mGraphic);
  end;
end;

/// <summary>Adressen der Flächen AImages, die noch zu laden sind. Leer, solange keine neu gegenüber AKept ist: Was
/// dort ohne Bild steht, ist schon angefordert, und eine neue Anforderung bräche das laufende Laden ab.</summary>
function UrlsToLoad(AImages: TList<TAtlasIssueImageBox>; AKept: TObjectDictionary<string, TGraphic>): TArray<string>;
var
  mImage: TAtlasIssueImageBox;
  mNew: Boolean;
begin
  Result := nil;
  mNew := False;
  for mImage in AImages do
  begin
    if (mImage.Url <> '') and (mImage.Graphic = nil) then
    begin
      Result := Result + [mImage.Url];
      mNew := mNew or not AKept.ContainsKey(mImage.Url);
    end;
  end;
  if not mNew then
  begin
    Result := nil;
  end;
end;

function TAtlasIssueSections.Build(var AState: TAtlasIssueViewState; AFlags: TAtlasIssueFlags;
  AKeepImages: Boolean): TArray<string>;
var
  mKept: TObjectDictionary<string, TGraphic>;
begin
  FState := AState;
  FFlags := AFlags;
  mKept := TObjectDictionary<string, TGraphic>.Create([doOwnsValues]);
  // Einmal ablegen, wenn alles steht, statt nach jedem Teil.
  FLayout.BeginUpdate;
  try
    if AKeepImages then
    begin
      KeepImages(FContent.Images, mKept);
    end;
    ClearContent;
    if FState.HasDetails and (FRules <> nil) then
    begin
      BuildDetails;
      ApplyLocks(Self, FState.Locks, FFlags);
    end;
    RestoreImages(Self, mKept);
    Result := UrlsToLoad(FContent.Images, mKept);
  finally
    FLayout.EndUpdate;
    mKept.Free;
  end;
  FReactions.RestoreFocus;
  AState.CommentsExpanded := FState.CommentsExpanded;
end;

procedure TAtlasIssueSections.SetLocks(const ALocks: TAtlasIssueLocks; AFlags: TAtlasIssueFlags);
begin
  FLayout.BeginUpdate;
  try
    ApplyLocks(Self, ALocks, AFlags);
  finally
    FLayout.EndUpdate;
  end;
end;

/// <summary>Fortschritt aller Akzeptanzkriterien in AFields zusammen (#3640).</summary>
function AcceptanceOf(const ARules: IAtlasIssueViewRules; const AFields: TArray<TAtlasIssueTextSection>):
  TAtlasChecklistProgress;
var
  mField: TAtlasIssueTextSection;
  mPart: TAtlasChecklistProgress;
begin
  Result := TAtlasChecklistProgress.Create(0, 0);
  for mField in AFields do
  begin
    if mField.Acceptance then
    begin
      mPart := ARules.ChecklistProgress(mField.Text);
      Result := TAtlasChecklistProgress.Create(Result.Done + mPart.Done, Result.Total + mPart.Total);
    end;
  end;
end;

procedure TAtlasIssueSections.BuildDetails;
var
  mProgress, mAcceptance: TAtlasChecklistProgress;
  mFields: TArray<TAtlasIssueTextSection>;
begin
  // Checklisten (#1273): Fortschritt in der Kopfzeile, Kästchen in der Beschreibung und den Akzeptanzkriterien.
  mProgress := TAtlasChecklistProgress.Create(0, 0);
  mAcceptance := mProgress;
  mFields := FRules.TextFields(FState.Details);
  if TAtlasIssueFlag.Checklists in FFlags then
  begin
    mProgress := FRules.ChecklistProgress(FState.Details.Description);
    mAcceptance := AcceptanceOf(FRules, mFields);
  end;
  AddHeader(mProgress, mAcceptance);
  AddSummary;
  AddDescription(mProgress);
  AddTextFields(mFields);
  AddComments;
  AddAttachments;
  if TAtlasIssueFlag.LinksAsTree in FFlags then
  begin
    AddLinkTree;
  end
  else
  begin
    AddLinkList;
  end;
end;

procedure TAtlasIssueSections.SetImage(const AUrl: string; AGraphic: TGraphic);
var
  mImage: TAtlasIssueImageBox;
  mOwned: Boolean;
  mCopy: TGraphic;
begin
  if AGraphic = nil then
  begin
    Exit;
  end;
  mOwned := False;
  try
    for mImage in FContent.Images do
    begin
      if mImage.Url <> AUrl then
      begin
        Continue;
      end;
      // Dasselbe Bild mehrfach: jede Fläche bekommt ein eigenes.
      if not mOwned then
      begin
        mImage.SetGraphic(AGraphic);
        mOwned := True;
      end
      else
      begin
        mCopy := TGraphicClass(AGraphic.ClassType).Create;
        mCopy.Assign(AGraphic);
        mImage.SetGraphic(mCopy);
      end;
    end;
  finally
    if not mOwned then
    begin
      AGraphic.Free;
    end;
  end;
end;

/// <summary>In der Liste AList (nil ohne) gewählte Verknüpfung aus ALinks; False ohne.</summary>
function SelectedListLink(AList: TListView; const ALinks: TArray<TAtlasTrackerLink>;
  out ALink: TAtlasTrackerLink): Boolean;
begin
  ALink := Default(TAtlasTrackerLink);
  Result := (AList <> nil) and (AList.Selected <> nil) and
    (TAtlasListRows.RowIndexOf(AList.Selected) <= High(ALinks));
  if Result then
  begin
    ALink := ALinks[TAtlasListRows.RowIndexOf(AList.Selected)];
  end;
end;

/// <summary>Gewählte Verknüpfung im Baum von AContent; False ohne.</summary>
function SelectedTreeLink(const AContent: TAtlasIssueFrameContent; out ALink: TAtlasTrackerLink): Boolean;
var
  mTree: TTreeView;
  mIndex: NativeInt;
begin
  ALink := Default(TAtlasTrackerLink);
  Result := False;
  mTree := AContent.LinkTree;
  if (mTree = nil) or (mTree.Selected = nil) or (mTree.Selected.Data = nil) then
  begin
    Exit;
  end;
  mIndex := NativeInt(mTree.Selected.Data) - 1;
  Result := (mIndex >= 0) and (mIndex <= High(AContent.TreeLinks));
  if Result then
  begin
    ALink := AContent.TreeLinks[mIndex];
  end;
end;

function TAtlasIssueSections.SelectedLink(APart: TAtlasIssuePart; out ALink: TAtlasTrackerLink): Boolean;
begin
  if APart = TAtlasIssuePart.LinkTree then
  begin
    Result := SelectedTreeLink(FContent, ALink);
  end
  else
  begin
    Result := SelectedListLink(FContent.Links, FState.Details.Links, ALink);
  end;
end;

function TAtlasIssueSections.SelectedAttachment(out AAttachment: TAtlasTrackerAttachment): Boolean;
var
  mList: TListView;
begin
  AAttachment := Default(TAtlasTrackerAttachment);
  mList := FContent.Attachments;
  Result := (mList <> nil) and (mList.Selected <> nil) and
    (TAtlasListRows.RowIndexOf(mList.Selected) <= High(FState.Details.Attachments));
  if Result then
  begin
    AAttachment := FState.Details.Attachments[TAtlasListRows.RowIndexOf(mList.Selected)];
  end;
end;

function TAtlasIssueSections.RevealAnchor: Boolean;
begin
  Result := False;
  if FContent.AnchorHead = nil then
  begin
    Exit;
  end;
  FLayout.ScrollTo(FContent.AnchorHead);
  Result := FRules.IsNew(FState.Details.Comments[FContent.AnchorComment], FState.MarkedAnchor);
end;

end.
