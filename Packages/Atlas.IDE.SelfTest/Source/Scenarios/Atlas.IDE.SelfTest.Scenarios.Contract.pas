unit Atlas.IDE.SelfTest.Scenarios.Contract;

// Szenarien des Selbsttests (#3638): die Werte, die zwischen Lesen, Abgleichen, Ablauf, Fenster und Bericht
// wandern. Ein Szenario ist eine Kennung mit Titel und Bereich, einer Stelle in einer Datei des Demo-Projekts,
// Schritten (Atlas-Befehl, Taste, Warten auf einen Prüfpunkt) und Erwartungen an Prüfpunkte
// (Atlas.IDE.Base.Foundation.SelfTest). Ein Szenario mit Fehler in seiner Datei wird nicht abgebrochen, sondern
// als Invalid gemeldet (Invalid trägt den Grund). Das Ergebnis eines Szenarios nennt Erwartetes und Erhaltenes
// als Daten, nicht als Satz: Fenster (Sprache der Oberfläche), Bericht und MCP-Werkzeug formulieren es selbst.
// Nur Werte, keine Abläufe.

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Schritts: Atlas-Befehl ausführen, Taste drücken, auf einen Prüfpunkt warten.</summary>
  TAtlasScenarioStepKind = (Command, Key, WaitFor);

  /// <summary>Vergleich eines Prüfpunkts mit der Vorgabe: Text enthalten (bei einer Liste in einem Eintrag),
  /// gleich (Text oder ganze Liste), Eintrag der Liste gleich, Anzahl (Einträge, bei Text 0 oder 1) gleich,
  /// mindestens, leer, nicht leer.</summary>
  TAtlasScenarioCompare = (Contains, Same, HasItem, CountIs, CountAtLeast, IsEmpty, NotEmpty);

  /// <summary>Wie ein Szenario seine Stelle in der Datei angibt: gar nicht (Schreibmarke bleibt), Zeile und
  /// Spalte oder „hinter Text“.</summary>
  TAtlasScenarioPlaceKind = (None, Position, AfterText);

  /// <summary>Stand eines Szenarios: noch nicht gelaufen, läuft, bestanden, fehlgeschlagen, Handschritt,
  /// ungültig (Fehler in der Datei).</summary>
  TAtlasScenarioOutcome = (NotRun, Running, Passed, Failed, Manual, Invalid);

  /// <summary>Woran ein Szenario scheiterte: nichts, Prüfpunkt hatte einen anderen Wert, Prüfpunkt wurde nie
  /// bereit, Erwartung erfüllt, aber nach der Höchstzeit, Ausnahme im Protokoll, Schritt nicht ausführbar, Lauf
  /// abgebrochen.</summary>
  TAtlasScenarioFailureKind = (None, Mismatch, NotReady, TooSlow, LogException, StepFailed, Aborted);
{$SCOPEDENUMS OFF}

  /// <summary>Bedingung an einen Prüfpunkt: Probe (Kennung, z. B. completion.items), Argument ('' ohne), die Art
  /// des Vergleichs und die Vorgabe. Text gilt für Contains, Same (als Text) und HasItem; Same mit Liste
  /// (SameList) vergleicht Texts; Number gilt für CountIs und CountAtLeast.</summary>
  TAtlasScenarioCondition = record
    Probe: string;
    Argument: string;
    Compare: TAtlasScenarioCompare;
    Text: string;
    SameList: Boolean;
    Texts: TArray<string>;
    Number: Integer;
  end;

  /// <summary>Ein Schritt. Command: Kennung des Atlas-Befehls (Befehlsliste in Base), Key: Tastenkürzel als Text
  /// („Ctrl+Space“); WaitFor wartet, bis Condition gilt, höchstens TimeoutMs (0 = Vorgabe des Szenarios).
  /// </summary>
  TAtlasScenarioStep = record
    Kind: TAtlasScenarioStepKind;
    Command: string;
    Condition: TAtlasScenarioCondition;
    TimeoutMs: Integer;
  end;

  /// <summary>Erwartung am Ende der Schritte: Condition muss gelten, in höchstens MaxMs nach dem letzten
  /// Schritt (0 = keine Höchstzeit; gewartet wird dann bis zur Zeitgrenze des Szenarios).</summary>
  TAtlasScenarioExpectation = record
    Condition: TAtlasScenarioCondition;
    MaxMs: Integer;
  end;

  /// <summary>Stelle in der Datei des Szenarios. Position: Line und Column (beide ab 1); AfterText: Cursor
  /// direkt hinter dem Vorkommen Occurrence (ab 1) von Text.</summary>
  TAtlasScenarioPlace = record
    Kind: TAtlasScenarioPlaceKind;
    Line: Integer;
    Column: Integer;
    Text: string;
    Occurrence: Integer;
  end;

  /// <summary>Ein Szenario. Project und FileName stehen so, wie die Szenariodatei sie nennt (Project relativ zum
  /// Ordner der Szenariodatei, FileName relativ zum Ordner des Projekts). Ein Invalid ungleich '' nennt den Grund eines
  /// Fehlers in der Datei; die übrigen Felder sind dann so weit gefüllt, wie die Datei es hergab. SourceFile und
  /// SourceLine zeigen auf die Szenariodatei (Zeile der Kennung, ab 1; 0 = unbekannt).</summary>
  TAtlasScenario = record
    Id: string;
    Title: string;
    Area: string;
    Project: string;
    FileName: string;
    Place: TAtlasScenarioPlace;
    Steps: TArray<TAtlasScenarioStep>;
    Expectations: TArray<TAtlasScenarioExpectation>;
    NoLogException: Boolean;
    TimeoutMs: Integer;
    Manual: Boolean;
    ManualText: string;
    Invalid: string;
    SourceFile: string;
    SourceLine: Integer;
  end;

  /// <summary>Ein Satz von Szenarien aus einer Datei (z. B. Rauchtests). Id wählt ATLAS_SELFTEST. Project und
  /// TimeoutMs sind die Vorgaben der Szenarien des Satzes.</summary>
  TAtlasScenarioSet = record
    Id: string;
    Title: string;
    SourceFile: string;
    Project: string;
    TimeoutMs: Integer;
    Scenarios: TArray<TAtlasScenario>;
  end;

  /// <summary>Warum ein Szenario scheiterte, als Daten: Kind, Probe (Kennung), Compare, ExpectedText und
  /// ActualText (Vorgabe und Wert, Listen als „[a, b]“), ElapsedMs seit dem letzten Schritt, MaxMs der
  /// Erwartung, Message (Ausnahme, Schritt oder Protokollzeile im Klartext) und StepNumber (ab 1) bei einem
  /// Schritt.</summary>
  TAtlasScenarioFailure = record
    Kind: TAtlasScenarioFailureKind;
    Probe: string;
    Compare: TAtlasScenarioCompare;
    ExpectedText: string;
    ActualText: string;
    ElapsedMs: Integer;
    MaxMs: Integer;
    Message: string;
    StepNumber: Integer;
  end;

  /// <summary>Ergebnis eines Szenarios. DurationMs: Dauer des Laufs; StepNumber von StepCount: wo das Szenario
  /// stand (0 vor dem ersten Schritt), StepText nennt den Schritt; LogExcerpt: die Zeilen des atlas.log seit
  /// Beginn des Szenarios, höchstens die letzten, bei Ausnahme im Protokoll.</summary>
  TAtlasScenarioResult = record
    Id: string;
    Outcome: TAtlasScenarioOutcome;
    DurationMs: Integer;
    Failure: TAtlasScenarioFailure;
    StepNumber: Integer;
    StepCount: Integer;
    StepText: string;
    LogExcerpt: TArray<string>;
  end;

implementation

end.
