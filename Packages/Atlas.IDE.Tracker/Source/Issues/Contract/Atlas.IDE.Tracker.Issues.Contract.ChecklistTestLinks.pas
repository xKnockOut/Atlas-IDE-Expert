/// <summary>Vertrag der Verknüpfung von Checklisten-Punkten mit Tests: Verknüpfung, Zustand und Bericht.</summary>
/// <remarks>
/// Typen der Verknüpfung von Akzeptanzkriterien (Punkten der Checkliste) mit
/// Tests (#2644), gemeinsam für die Logik (Atlas.IDE.Tracker.Issues.ChecklistTestLinks)
/// und das Fenster „Atlas-Issue“.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Checklist;

type
{$SCOPEDENUMS ON}
  /// <summary>Letzter Zustand eines verknüpften Tests: nicht gelaufen (oder unbekannt), grün, rot.</summary>
  TAtlasLinkedTestState = (NotRun, Passed, Failed);
  /// <summary>Zustand eines Punkts: ohne Test, nicht alle gelaufen, alle grün, mindestens einer rot.</summary>
  TAtlasChecklistCoverage = (NoTest, NotRun, Passed, Failed);
  /// <summary>Was Atlas mit einem Punkt tut: nichts, Abhaken anbieten, ohne Rückfrage abhaken
  /// (issues.checklistTests.autoCheck) oder einen abgehakten Punkt mit rotem Test markieren.</summary>
  TAtlasChecklistTestAction = (None, OfferCheck, Check, MarkFailed);
{$SCOPEDENUMS OFF}

  /// <summary>Gespeicherte Verknüpfung eines Punkts (Wortlaut) mit Tests (volle Namen).</summary>
  TAtlasChecklistTestLink = record
    /// <summary>Wortlaut des Punkts beim Verknüpfen bzw. beim letzten Wiedererkennen.</summary>
    ItemText: string;
    /// <summary>Volle Namen der Tests (Unit.Fixture.Methode oder Fixture.Methode).</summary>
    Tests: TArray<string>;
  end;

  /// <summary>Ein verknüpfter Test mit seinem letzten Zustand.</summary>
  TAtlasLinkedTest = record
    /// <summary>Voller Name des Tests.</summary>
    Name: string;
    /// <summary>Letzter Zustand; NotRun, wenn das Modul Tests ihn nicht kennt.</summary>
    State: TAtlasLinkedTestState;
  end;

  /// <summary>Ein Punkt der Checkliste mit seinen Tests, seinem Zustand und der Entscheidung.</summary>
  TAtlasChecklistItemTests = record
    /// <summary>Der Punkt, wie TAtlasTrackerChecklist.Items ihn liefert.</summary>
    Item: TAtlasChecklistItem;
    /// <summary>Verknüpfte Tests mit Zustand (Chips); leer ohne Verknüpfung.</summary>
    Tests: TArray<TAtlasLinkedTest>;
    /// <summary>Gesamtzustand der Tests.</summary>
    Coverage: TAtlasChecklistCoverage;
    /// <summary>Entscheidung für den Punkt.</summary>
    Action: TAtlasChecklistTestAction;
  end;

  /// <summary>Alle Punkte einer Beschreibung mit Tests und die verwaisten Verknüpfungen.</summary>
  TAtlasChecklistTestsReport = record
    /// <summary>Punkte in der Reihenfolge der Beschreibung.</summary>
    Items: TArray<TAtlasChecklistItemTests>;
    /// <summary>Verknüpfungen, deren Punkt nicht mehr eindeutig wiederzuerkennen ist.</summary>
    Orphans: TArray<TAtlasChecklistTestLink>;
    /// <summary>Anzahl der Punkte mit der Entscheidung AAction („2 Punkte sind jetzt durch Tests belegt“).</summary>
    function CountOf(AAction: TAtlasChecklistTestAction): Integer;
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

{ TAtlasChecklistEndNotice }

function TAtlasChecklistEndNotice.Any: Boolean;
begin
  Result := (Length(WithoutTest) > 0) or (Length(WithFailedTest) > 0);
end;

end.
