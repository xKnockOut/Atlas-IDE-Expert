/// <summary>Oberflächentexte des Features Hover auf Deutsch und Englisch.</summary>
/// <remarks>
/// Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Eigene Unit, damit ein neuer Text des
/// Features nicht `Atlas.Plugin.Localization.Strings` ändert, die fast der ganze Kern verwendet; dort bleiben
/// gemeinsame Texte. TAtlasHoverTexts trägt die Texte zum Satz (Hover.Hosting.Layout); was vom gezeigten Inhalt
/// abhängt, ergänzt TAtlasHoverView.Texts (Hover.Hosting.View).</remarks>
unit Atlas.IDE.Editor.Hover.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennungen der Texte des Features.</summary>
  TAtlasHoverTextId = (
    HoverInheritance, HoverTargetType, HoverPinned, HoverGoTo, HoverUsages, HoverUsagesCount, HoverCopy, HoverHelp,
    HoverKeyUsages, HoverKeyCopy, ProblemsSourceAtlas, ProblemsStale, AccessHover,
    HoverCopySelection, ProblemsSourceInactive, ProblemsSourceUses, UsesRemove, UsesRemoveAll, UsesMove,
    HoverDebugPending, PublishedSummary, PublishedInherited, PublishedOnlyDefaults, PublishedProperties,
    PublishedEvents, PublishedName, PublishedType, PublishedDefault, PublishedDeclared, PublishedImplicit,
    PublishedMoreProperties, PublishedMoreEvents, PublishedEventsNote, PublishedArrayProperty,
    PublishedDefaultProperty, PublishedDefaultPropertyNote, PublishedCopyList, PublishedVclNote, HoverShowGraph,
    HoverDebugExplaining, HoverDebugChecked, ReassignedOne, ReassignedCount, ProblemsExplain, ProblemsDocWiki,
    ProblemsCause, HoverShowExample, HoverHideExample, HoverNoExample, HoverDebugNeedsCalls, HoverDebugNeedsCallsReason,
    HoverDebugEvaluateCalls, FactsBindingsFrom, FactsWired, FactsNoHandler, FactsForm, FactsCode, FactsCleared,
    FactsMoreEvents, FactsRaises, FactsRtl, FactsIncomplete, FactsVirtuals, FactsPointers, FactsLimit,
    FactsMoreRaises, MembersHeading, MembersMethods, MembersMore, MembersOmitted, MembersImplements, MembersAll,
    MembersPublished, HoverShowPath, HoverReportFalseAlarm, FactsEffects, FactsFirstSite);

  /// <summary>Texte der Abschnitte Typargumente (#2566), verdrahtete Handler (#2592), Wirkungen (#3928) und „Kann
  /// auslösen“ (#2598).</summary>
  TAtlasHoverFactTexts = record
    /// <summary>„aus %s“ hinter den Bindungen.</summary>
    BindingsFrom: string;
    Wired: string;
    NoHandler: string;
    Form: string;
    Code: string;
    /// <summary>„wird gelöst in %s“.</summary>
    Cleared: string;
    /// <summary>„+ %d weitere“.</summary>
    MoreEvents: string;
    /// <summary>„Wirkungen:“ und „Erste Stelle:“ (#3928).</summary>
    Effects: string;
    FirstSite: string;
    /// <summary>„Kann auslösen (bis Tiefe %d)“.</summary>
    Raises: string;
    Rtl: string;
    Incomplete: string;
    /// <summary>Formate mit %d.</summary>
    Virtuals: string;
    Pointers: string;
    Limit: string;
    /// <summary>„und %d weitere“.</summary>
    MoreRaises: string;
    /// <summary>Mitgliedertabelle (#3076): Überschrift, „Methoden (%d)“, „+ %d weitere …“, „%d weitere nicht
    /// geladen“, „setzt um: %s“, Wechsel „Alle Mitglieder (%d)“ und zurück zur published-Ansicht.</summary>
    MembersHeading: string;
    MembersMethods: string;
    MembersMore: string;
    MembersOmitted: string;
    MembersImplements: string;
    MembersAll: string;
    MembersPublished: string;
    /// <summary>Texte in der eingestellten Sprache.</summary>
    class function Current: TAtlasHoverFactTexts; static;
  end;

  /// <summary>Texte des Satzes in der Sprache der Oberfläche.</summary>
  TAtlasHoverTexts = record
    /// <summary>Art zu View.Data.Kind (Klasse, Methode …); '' wenn unbekannt.</summary>
    KindCaption: string;
    Pinned: string;
    Inheritance: string;
    /// <summary>Format mit %s für den Typ der Kette.</summary>
    TargetType: string;
    /// <summary>Format mit %s für den Titel.</summary>
    Navigate: string;
    Usages: string;
    /// <summary>Format mit %d für die Anzahl.</summary>
    UsagesCount: string;
    Copy: string;
    CopySelection: string;
    Help: string;
    KeyUsages: string;
    KeyCopy: string;
    SourceAtlas: string;
    SourceInactive: string;
    /// <summary>Herkunft eines uses-Hinweises und seine Aktionen (#621).</summary>
    SourceUses: string;
    UsesRemove: string;
    UsesRemoveAll: string;
    UsesMove: string;
    /// <summary>„Graph zeigen“ unter einem Unit-Zyklus (#896); '' = kein Link.</summary>
    ShowGraph: string;
    /// <summary>„Pfad zeigen“ unter einem Datenflussbefund mit Weg (#2574); '' = kein Link.</summary>
    ShowPath: string;
    /// <summary>Befund-Hover (#909): Pillen je Art und die Aktionen unterdrücken und einstellen.</summary>
    KindError: string;
    KindWarning: string;
    KindInfo: string;
    Suppress: string;
    Configure: string;
    /// <summary>„Fehlalarm melden …“ (#2604); '' = kein Link (Modul fehlt oder Funktion aus).</summary>
    ReportFalseAlarm: string;
    /// <summary>Erklärungen (#54): Links „Erklären“ und „DocWiki“, Format mit %s für die typische Ursache.
    /// </summary>
    Explain: string;
    DocWiki: string;
    /// <summary>„Vergleichen“ unter einem fehlgeschlagenen Test mit Werten (#1779).</summary>
    Compare: string;
    Cause: string;
    Stale: string;
    /// <summary>Beispiel aus dem Regelkatalog (#145): Link zum Auf- und Zuklappen, Überschriften falsch/richtig.
    /// </summary>
    ShowExample: string;
    HideExample: string;
    ExampleBad: string;
    ExampleGood: string;
    /// <summary>Zusatz eines vom Build bestätigten Befunds (#1024): „vom Compiler bestätigt“; mit Code
    /// „vom Compiler bestätigt (%s)“.</summary>
    Confirmed: string;
    ConfirmedCode: string;
    /// <summary>Statt des Werts, solange der Debugger noch auswertet (#891).</summary>
    DebugPending: string;
    /// <summary>„kein Zugriff“ (#840): solange die Ursache ermittelt wird, Überschrift der geprüften Punkte.
    /// </summary>
    DebugExplaining: string;
    DebugChecked: string;
    /// <summary>Neu zugewiesene Variablen (#712): „Einmal neu zugewiesen (Zeile %s)“ und
    /// „Neu zugewiesen: %d Zuweisungen (Zeilen %s)“.</summary>
    ReassignedOne: string;
    ReassignedCount: string;
    /// <summary>published-Mitglieder (#110): Format mit %d, %d für Properties und Ereignisse; Schalter,
    /// Abschnitte, Spaltenköpfe, Formate „+ %d weitere …“, Hinweise und „Liste kopieren“.</summary>
    PublishedSummary: string;
    PublishedInherited: string;
    PublishedOnlyDefaults: string;
    PublishedProperties: string;
    PublishedEvents: string;
    PublishedName: string;
    PublishedType: string;
    PublishedDefault: string;
    PublishedDeclared: string;
    PublishedImplicit: string;
    PublishedMoreProperties: string;
    PublishedMoreEvents: string;
    PublishedEventsNote: string;
    PublishedArrayProperty: string;
    PublishedDefaultProperty: string;
    PublishedDefaultPropertyNote: string;
    PublishedCopyList: string;
    PublishedVclNote: string;
    /// <summary>Zeile „Konfidenz: …“ je Problem in der Reihenfolge von View.Problems; '' ohne (auch bei hoher
    /// Konfidenz, #909).</summary>
    Confidences: TArray<string>;
    /// <summary>Typargumente, verdrahtete Handler und „Kann auslösen“ (#2566, #2592, #2598).</summary>
    Facts: TAtlasHoverFactTexts;
    /// <summary>Texte in der eingestellten Sprache; KindCaption, ShowPath, ReportFalseAlarm und Confidences hängen
    /// vom Inhalt ab und bleiben leer.</summary>
    class function Current: TAtlasHoverTexts; static;
  end;

  /// <summary>Zugriff auf die Texttabelle.</summary>
  TAtlasHoverStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasHoverTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasHoverTextId; const AArgs: array of const): string; static;
    /// <summary>Art AKind des Servers (class, method …) als Wort der Oberfläche; '' wenn unbekannt.</summary>
    class function KindCaption(const AKind: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasHoverTextId] of string = (
    ('Vererbung',
     'Zieltyp %s',
     'angeheftet',
     'Gehe zu %s',
     'Verwendungen',
     'Verwendungen (%d)',
     'Deklaration kopieren',
     'Hilfe',
     'Umschalt+F12',
     'Strg+C',
     'Atlas',
     'seit dem letzten Prüfen geändert',
     'Atlas Tooltip',
     'Markierung kopieren',
     'Bedingte Kompilierung',
     'Atlas · uses',
     'Entfernen',
     'Alle ungenutzten entfernen',
     'In implementation-uses verschieben',
     'wird ausgewertet …',
     'published: %d Properties · %d Ereignisse',
     'geerbte',
     'nur mit default',
     'Properties',
     'Ereignisse',
     'Name',
     'Typ',
     'Vorgabe',
     'deklariert in',
     'implizit',
     '+ %d weitere Properties',
     '+ %d weitere Ereignisse',
     'erkannt am Methodenzeiger-Typ, nicht am Namen',
     'Array-Property',
     'Standard-Property',
     '„default“ heißt hier nicht Vorgabewert',
     'Liste kopieren',
     'geerbte aus der VCL nur mit VCL-Quellen im Index',
     'Graph zeigen',
     'Ursache wird ermittelt …',
     'Geprüft, ohne Treffer:',
     'Einmal neu zugewiesen (Zeile %s)',
     'Neu zugewiesen: %d Zuweisungen (Zeilen %s)',
     'Erklären',
     'DocWiki',
     'Typische Ursache: %s',
     'Beispiel zeigen',
     'Beispiel ausblenden',
     'Der Regelkatalog hat zu dieser Regel keine Beschreibung.',
     '‹braucht Aufrufe›',
     'Der Wert braucht Funktionsaufrufe (Getter, Funktionen) – Klick wertet aus.',
     'Mit Aufrufen auswerten',
     'aus %s',
     'Verdrahtet:',
     'Kein Handler gefunden (Formulare und Code der Unit)',
     'Formular',
     'Code',
     'wird gelöst in %s',
     '+ %d weitere',
     'Kann auslösen (bis Tiefe %d)',
     'RTL',
     'unvollständig',
     '%d virtuelle Aufrufe nicht verfolgt',
     '%d Methodenzeiger nicht verfolgt',
     'Grenze erreicht',
     'und %d weitere',
     'Mitglieder',
     'Methoden (%d)',
     '+ %d weitere …',
     '%d weitere nicht geladen',
     'setzt um: %s',
     'Alle Mitglieder (%d)',
     'published-Ansicht',
     'Pfad zeigen',
     'Fehlalarm melden …',
     'Wirkungen:',
     'Erste Stelle:'),
    ('Inheritance',
     'Target type %s',
     'pinned',
     'Go to %s',
     'Usages',
     'Usages (%d)',
     'Copy declaration',
     'Help',
     'Shift+F12',
     'Ctrl+C',
     'Atlas',
     'changed since the last check',
     'Atlas tooltip',
     'Copy selection',
     'Conditional compilation',
     'Atlas · uses',
     'Remove',
     'Remove all unused',
     'Move to implementation uses',
     'evaluating …',
     'published: %d properties · %d events',
     'inherited',
     'only with default',
     'Properties',
     'Events',
     'Name',
     'Type',
     'Default',
     'declared in',
     'implicit',
     '+ %d more properties',
     '+ %d more events',
     'detected by method pointer type, not by name',
     'Array property',
     'Default property',
     '"default" does not mean a default value here',
     'Copy list',
     'inherited VCL members only with VCL sources in the index',
     'Show graph',
     'Finding the cause …',
     'Checked without a match:',
     'Reassigned once (line %s)',
     'Reassigned: %d assignments (lines %s)',
     'Explain',
     'DocWiki',
     'Typical cause: %s',
     'Show example',
     'Hide example',
     'The rule catalog has no description for this rule.',
     '‹needs calls›',
     'The value needs function calls (getters, functions) – click to evaluate.',
     'Evaluate with calls',
     'from %s',
     'Wired:',
     'No handler found (forms and code of the unit)',
     'Form',
     'Code',
     'is cleared in %s',
     '+ %d more',
     'Can raise (up to depth %d)',
     'RTL',
     'incomplete',
     '%d virtual calls not followed',
     '%d method pointers not followed',
     'limit reached',
     'and %d more',
     'Members',
     'Methods (%d)',
     '+ %d more …',
     '%d more not loaded',
     'implements: %s',
     'All members (%d)',
     'Published view',
     'Show path',
     'Report false alarm …',
     'Effects:',
     'First site:'));

{ TAtlasHoverFactTexts }

class function TAtlasHoverFactTexts.Current: TAtlasHoverFactTexts;
begin
  Result.BindingsFrom := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsBindingsFrom);
  Result.Wired := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsWired);
  Result.NoHandler := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsNoHandler);
  Result.Form := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsForm);
  Result.Code := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsCode);
  Result.Cleared := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsCleared);
  Result.MoreEvents := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsMoreEvents);
  Result.Effects := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsEffects);
  Result.FirstSite := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsFirstSite);
  Result.Raises := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsRaises);
  Result.Rtl := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsRtl);
  Result.Incomplete := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsIncomplete);
  Result.Virtuals := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsVirtuals);
  Result.Pointers := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsPointers);
  Result.Limit := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsLimit);
  Result.MoreRaises := TAtlasHoverStrings.Text(TAtlasHoverTextId.FactsMoreRaises);
  Result.MembersHeading := TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersHeading);
  Result.MembersMethods := TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersMethods);
  Result.MembersMore := TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersMore);
  Result.MembersOmitted := TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersOmitted);
  Result.MembersImplements := TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersImplements);
  Result.MembersAll := TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersAll);
  Result.MembersPublished := TAtlasHoverStrings.Text(TAtlasHoverTextId.MembersPublished);
end;

/// <summary>Kopfzeile, Navigation und Aktionsleiste.</summary>
procedure SetActionTexts(var ATexts: TAtlasHoverTexts);
begin
  ATexts.Pinned := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverPinned);
  ATexts.Inheritance := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverInheritance);
  ATexts.TargetType := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverTargetType);
  ATexts.Navigate := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverGoTo);
  ATexts.Usages := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverUsages);
  ATexts.UsagesCount := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverUsagesCount);
  ATexts.Copy := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverCopy);
  ATexts.CopySelection := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverCopySelection);
  ATexts.Help := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverHelp);
  ATexts.KeyUsages := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverKeyUsages);
  ATexts.KeyCopy := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverKeyCopy);
  ATexts.DebugPending := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverDebugPending);
  ATexts.DebugExplaining := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverDebugExplaining);
  ATexts.DebugChecked := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverDebugChecked);
  ATexts.ReassignedOne := TAtlasHoverStrings.Text(TAtlasHoverTextId.ReassignedOne);
  ATexts.ReassignedCount := TAtlasHoverStrings.Text(TAtlasHoverTextId.ReassignedCount);
  ATexts.Facts := TAtlasHoverFactTexts.Current;
end;

/// <summary>Probleme, uses-Hinweise und Befund-Hover (#621, #909, #1024).</summary>
procedure SetProblemTexts(var ATexts: TAtlasHoverTexts);
begin
  ATexts.SourceAtlas := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsSourceAtlas);
  ATexts.Confirmed := TAtlasStrings.Text(TAtlasTextId.ProblemsCompilerConfirmed);
  ATexts.ConfirmedCode := TAtlasStrings.Text(TAtlasTextId.ProblemsCompilerConfirmedCode);
  ATexts.SourceInactive := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsSourceInactive);
  ATexts.SourceUses := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsSourceUses);
  ATexts.UsesRemove := TAtlasHoverStrings.Text(TAtlasHoverTextId.UsesRemove);
  ATexts.UsesRemoveAll := TAtlasHoverStrings.Text(TAtlasHoverTextId.UsesRemoveAll);
  ATexts.UsesMove := TAtlasHoverStrings.Text(TAtlasHoverTextId.UsesMove);
  ATexts.ShowGraph := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverShowGraph);
  ATexts.KindError := TAtlasStrings.Text(TAtlasTextId.ProblemsKindError);
  ATexts.KindWarning := TAtlasStrings.Text(TAtlasTextId.ProblemsKindWarning);
  ATexts.KindInfo := TAtlasStrings.Text(TAtlasTextId.ProblemsKindInfo);
  ATexts.Suppress := TAtlasStrings.Text(TAtlasTextId.ProblemsMenuSuppress);
  ATexts.Configure := TAtlasStrings.Text(TAtlasTextId.ProblemsMenuConfigure);
  ATexts.Explain := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsExplain);
  ATexts.DocWiki := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsDocWiki);
  ATexts.Compare := TAtlasStrings.Text(TAtlasTextId.TestsCompareValues);
  ATexts.Cause := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsCause);
  ATexts.Stale := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsStale);
  ATexts.ShowExample := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverShowExample);
  ATexts.HideExample := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverHideExample);
  ATexts.ExampleBad := TAtlasStrings.Text(TAtlasTextId.ProblemsExplainBad);
  ATexts.ExampleGood := TAtlasStrings.Text(TAtlasTextId.ProblemsExplainGood);
end;

/// <summary>published-Mitglieder (#110).</summary>
procedure SetPublishedTexts(var ATexts: TAtlasHoverTexts);
begin
  ATexts.PublishedSummary := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedSummary);
  ATexts.PublishedInherited := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedInherited);
  ATexts.PublishedOnlyDefaults := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedOnlyDefaults);
  ATexts.PublishedProperties := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedProperties);
  ATexts.PublishedEvents := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedEvents);
  ATexts.PublishedName := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedName);
  ATexts.PublishedType := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedType);
  ATexts.PublishedDefault := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedDefault);
  ATexts.PublishedDeclared := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedDeclared);
  ATexts.PublishedImplicit := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedImplicit);
  ATexts.PublishedMoreProperties := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedMoreProperties);
  ATexts.PublishedMoreEvents := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedMoreEvents);
  ATexts.PublishedEventsNote := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedEventsNote);
  ATexts.PublishedArrayProperty := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedArrayProperty);
  ATexts.PublishedDefaultProperty := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedDefaultProperty);
  ATexts.PublishedDefaultPropertyNote := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedDefaultPropertyNote);
  ATexts.PublishedCopyList := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedCopyList);
  ATexts.PublishedVclNote := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedVclNote);
end;

{ TAtlasHoverTexts }

class function TAtlasHoverTexts.Current: TAtlasHoverTexts;
begin
  Result := Default(TAtlasHoverTexts);
  SetActionTexts(Result);
  SetProblemTexts(Result);
  SetPublishedTexts(Result);
end;

{ TAtlasHoverStrings }

class function TAtlasHoverStrings.Text(AId: TAtlasHoverTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasHoverStrings.Fmt(AId: TAtlasHoverTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

class function TAtlasHoverStrings.KindCaption(const AKind: string): string;
const
  cKinds: array[0..15] of string = ('class', 'classref', 'object', 'record', 'interface', 'helper', 'enum', 'type',
    'method', 'constructor', 'routine', 'property', 'field', 'variable', 'constant', 'enumMember');
  cIds: array[0..15] of TAtlasTextId = (TAtlasTextId.KindClass, TAtlasTextId.KindClassRef, TAtlasTextId.KindObject,
    TAtlasTextId.KindRecord, TAtlasTextId.KindInterface, TAtlasTextId.KindHelper, TAtlasTextId.KindEnum,
    TAtlasTextId.KindType, TAtlasTextId.KindMethod, TAtlasTextId.KindConstructor, TAtlasTextId.KindRoutine,
    TAtlasTextId.KindProperty, TAtlasTextId.KindField, TAtlasTextId.KindVariable, TAtlasTextId.KindConstant,
    TAtlasTextId.KindEnumMember);
var
  mIndex: Integer;
begin
  mIndex := IndexStr(AKind, cKinds);
  if mIndex < 0 then
  begin
    Result := '';
  end
  else
  begin
    Result := TAtlasStrings.Text(cIds[mIndex]);
  end;
end;

end.
