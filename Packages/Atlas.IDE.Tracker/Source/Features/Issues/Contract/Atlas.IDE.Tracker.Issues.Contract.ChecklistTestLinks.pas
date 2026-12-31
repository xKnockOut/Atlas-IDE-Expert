/// <summary>Vertrag der Verknüpfung von Checklisten-Punkten mit Tests: Verknüpfung, Zustand und Bericht.</summary>
/// <remarks>
/// Typen der Verknüpfung von Akzeptanzkriterien (Punkten der Checkliste) mit
/// Tests (#2644), gemeinsam für die Logik (Atlas.IDE.Tracker.Issues.Internals.ChecklistTestLinks,
/// Atlas.IDE.Tracker.Issues.Internals.ChecklistTestChips), den Ablauf
/// (Atlas.IDE.Tracker.Issues.Internals.ChecklistTestFlow)
/// und das Fenster „Atlas-Issue“.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks;

interface

uses
  Atlas.Plugin.Markdown.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Letzter Zustand eines verknüpften Tests: nicht gelaufen (oder unbekannt), grün, rot.</summary>
  TAtlasLinkedTestState = (NotRun, Passed, Failed);
  /// <summary>Zustand eines Punkts: ohne Test, nicht alle gelaufen, alle grün, mindestens einer rot.</summary>
  TAtlasChecklistCoverage = (NoTest, NotRun, Passed, Failed);
  /// <summary>Was Atlas mit einem Punkt tut: nichts, Abhaken anbieten, ohne Rückfrage abhaken
  /// (issues.checklistTests.autoCheck) oder einen abgehakten Punkt mit rotem Test markieren.</summary>
  TAtlasChecklistTestAction = (None, OfferCheck, Check, MarkFailed);
  /// <summary>Wunsch aus dem Fenster „Atlas-Issue“.</summary>
  TAtlasChecklistTestWish = (
    /// <summary>„Mit Test verknüpfen …“ für den Punkt.</summary>
    Pick,
    /// <summary>„Test am Cursor verknüpfen“ für den Punkt.</summary>
    AtCursor,
    /// <summary>Verknüpfung mit einem Test lösen; ohne Test alle des Punkts (verwaiste).</summary>
    Unlink,
    /// <summary>Zum Test springen.</summary>
    GoToTest,
    /// <summary>Test ausführen.</summary>
    RunTest,
    /// <summary>„Abhaken“: alle offenen Punkte, deren Tests grün sind.</summary>
    CheckCovered);
{$SCOPEDENUMS OFF}

  /// <summary>Entscheidungen, nach denen sich Punkte auswählen lassen.</summary>
  TAtlasChecklistTestActions = set of TAtlasChecklistTestAction;

  /// <summary>Benennt einen Punkt der Checkliste: sein Wortlaut und der wievielte mit diesem Wortlaut er ist
  /// (gleiche Punkte unter verschiedenen Überschriften).</summary>
  TAtlasChecklistItemRef = record
    /// <summary>Wortlaut des Punkts; '' = kein Punkt.</summary>
    Text: string;
    /// <summary>Nummer unter den Punkten gleichen Wortlauts, ab 0.</summary>
    Number: Integer;
    /// <summary>Der Punkt Nummer ANumber mit dem Wortlaut AText.</summary>
    class function Create(const AText: string; ANumber: Integer): TAtlasChecklistItemRef; static;
  end;

  /// <summary>Gespeicherte Verknüpfung eines Punkts (Wortlaut) mit Tests (volle Namen).</summary>
  TAtlasChecklistTestLink = record
    /// <summary>Wortlaut des Punkts beim Verknüpfen bzw. beim letzten Wiedererkennen.</summary>
    ItemText: string;
    /// <summary>Nummer des Punkts unter denen gleichen Wortlauts, ab 0.</summary>
    Number: Integer;
    /// <summary>So viele Punkte dieses Wortlauts gab es beim letzten Wiedererkennen; 0 = noch nie gesehen.</summary>
    Same: Integer;
    /// <summary>Wortlaut der ähnlichen Punkte, die beim letzten Wiedererkennen daneben standen: Fällt der eigene
    /// weg, ist keiner von ihnen sein Nachfolger.</summary>
    Similar: TArray<string>;
    /// <summary>Volle Namen der Tests (Unit.Fixture.Methode oder Fixture.Methode).</summary>
    Tests: TArray<string>;
    /// <summary>Der verknüpfte Punkt.</summary>
    function Ref: TAtlasChecklistItemRef;
  end;

  /// <summary>Ein verknüpfter Test mit seinem letzten Zustand.</summary>
  TAtlasLinkedTest = record
    /// <summary>Voller Name des Tests.</summary>
    Name: string;
    /// <summary>Letzter Zustand; NotRun, wenn das Modul Tests ihn nicht kennt.</summary>
    State: TAtlasLinkedTestState;
    /// <summary>War der Test im letzten beendeten Lauf dabei? Nur danach hakt autoCheck ab.</summary>
    Ran: Boolean;
  end;

  /// <summary>Ein Punkt der Checkliste mit seinen Tests, seinem Zustand und der Entscheidung.</summary>
  TAtlasChecklistItemTests = record
    /// <summary>Der Punkt, wie TAtlasChecklist.Items ihn liefert.</summary>
    Item: TAtlasChecklistItem;
    /// <summary>Nummer des Punkts unter denen gleichen Wortlauts, ab 0.</summary>
    Number: Integer;
    /// <summary>Verknüpfte Tests mit Zustand (Chips); leer ohne Verknüpfung.</summary>
    Tests: TArray<TAtlasLinkedTest>;
    /// <summary>Gesamtzustand der Tests.</summary>
    Coverage: TAtlasChecklistCoverage;
    /// <summary>Entscheidung für den Punkt.</summary>
    Action: TAtlasChecklistTestAction;
    /// <summary>Benennt den Punkt in Wünschen und Verknüpfungen.</summary>
    function Ref: TAtlasChecklistItemRef;
  end;

  /// <summary>Alle Punkte einer Beschreibung mit Tests und die verwaisten Verknüpfungen.</summary>
  TAtlasChecklistTestsReport = record
    /// <summary>Punkte in der Reihenfolge der Beschreibung.</summary>
    Items: TArray<TAtlasChecklistItemTests>;
    /// <summary>Verknüpfungen, deren Punkt nicht mehr eindeutig wiederzuerkennen ist.</summary>
    Orphans: TArray<TAtlasChecklistTestLink>;
    /// <summary>Anzahl der Punkte mit der Entscheidung AAction („2 Punkte sind jetzt durch Tests belegt“).</summary>
    function CountOf(AAction: TAtlasChecklistTestAction): Integer;
    /// <summary>Offene Punkte, deren Tests alle grün sind (zum Abhaken).</summary>
    function CoveredCount: Integer;
    /// <summary>Hat mindestens ein Punkt einen Test?</summary>
    function AnyTest: Boolean;
    /// <summary>Gibt es Verknüpfungen, auch verwaiste?</summary>
    function AnyLink: Boolean;
  end;

  /// <summary>Was das Fenster „Atlas-Issue“ zu den Tests der Checkliste zeigt.</summary>
  TAtlasChecklistTestsShown = record
    /// <summary>issues.checklistTests ist an und das Modul Tests da; sonst keine Marken und kein Menü.</summary>
    Available: Boolean;
    /// <summary>Punkte der gezeigten Beschreibung mit ihren Tests.</summary>
    Report: TAtlasChecklistTestsReport;
  end;

  /// <summary>Marke hinter einem Punkt: der Test ('' = „kein Test“) und die Nummer des Punkts.</summary>
  TAtlasChecklistTestMark = record
    /// <summary>Nummer des Punkts (ab 0).</summary>
    Item: Integer;
    /// <summary>Voller Name des Tests; '' an der Marke „kein Test“.</summary>
    Test: string;
  end;

  /// <summary>Wunsch AWish aus dem Fenster „Atlas-Issue“ mit Punkt und Test.</summary>
  TAtlasChecklistTestRequest = record
    /// <summary>Was zu tun ist.</summary>
    Wish: TAtlasChecklistTestWish;
    /// <summary>Punkt bzw. Punkt der verwaisten Verknüpfung; Wortlaut '' ohne.</summary>
    Item: TAtlasChecklistItemRef;
    /// <summary>Voller Name des Tests; '' ohne.</summary>
    Test: string;
    /// <summary>Wunsch AWish zum Punkt AItem und zum Test ATest.</summary>
    class function Create(AWish: TAtlasChecklistTestWish; const AItem: TAtlasChecklistItemRef;
      const ATest: string): TAtlasChecklistTestRequest; static;
  end;

  /// <summary>Hinweis beim Beenden des Issues: Punkte ohne Test und Punkte mit rotem Test; blockiert nicht.</summary>
  TAtlasChecklistEndNotice = record
    /// <summary>Text der Punkte ohne verknüpften Test.</summary>
    WithoutTest: TArray<string>;
    /// <summary>Text der Punkte mit mindestens einem roten Test.</summary>
    WithFailedTest: TArray<string>;
    /// <summary>Gibt es etwas zu nennen?</summary>
    function Any: Boolean;
  end;

implementation

{ TAtlasChecklistItemRef }

class function TAtlasChecklistItemRef.Create(const AText: string; ANumber: Integer): TAtlasChecklistItemRef;
begin
  Result.Text := AText;
  Result.Number := ANumber;
end;

{ TAtlasChecklistTestLink }

function TAtlasChecklistTestLink.Ref: TAtlasChecklistItemRef;
begin
  Result := TAtlasChecklistItemRef.Create(ItemText, Number);
end;

{ TAtlasChecklistItemTests }

function TAtlasChecklistItemTests.Ref: TAtlasChecklistItemRef;
begin
  Result := TAtlasChecklistItemRef.Create(Item.Text, Number);
end;

{ TAtlasChecklistTestsReport }

function TAtlasChecklistTestsReport.CountOf(AAction: TAtlasChecklistTestAction): Integer;
var
  mItem: TAtlasChecklistItemTests;
begin
  Result := 0;
  for mItem in Items do
  begin
    if mItem.Action = AAction then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasChecklistTestsReport.CoveredCount: Integer;
begin
  Result := CountOf(TAtlasChecklistTestAction.OfferCheck) + CountOf(TAtlasChecklistTestAction.Check);
end;

function TAtlasChecklistTestsReport.AnyTest: Boolean;
var
  mItem: TAtlasChecklistItemTests;
begin
  Result := False;
  for mItem in Items do
  begin
    Result := Result or (Length(mItem.Tests) > 0);
  end;
end;

function TAtlasChecklistTestsReport.AnyLink: Boolean;
begin
  Result := AnyTest or (Length(Orphans) > 0);
end;

{ TAtlasChecklistTestRequest }

class function TAtlasChecklistTestRequest.Create(AWish: TAtlasChecklistTestWish; const AItem: TAtlasChecklistItemRef;
  const ATest: string): TAtlasChecklistTestRequest;
begin
  Result.Wish := AWish;
  Result.Item := AItem;
  Result.Test := ATest;
end;

{ TAtlasChecklistEndNotice }

function TAtlasChecklistEndNotice.Any: Boolean;
begin
  Result := (Length(WithoutTest) > 0) or (Length(WithFailedTest) > 0);
end;

end.
