/// <summary>Vertrag der Texte zu Projektaufgaben, die nur die Shell zeigt oder weitergibt.</summary>
/// <remarks>
/// Die Texte selbst stehen beim Feature (Atlas.IDE.Build.Tasks.Providers.Texts), in der Sprache der Oberfläche.
/// </remarks>
unit Atlas.IDE.Build.Tasks.Contract.Texts;

interface

uses
  Atlas.IDE.Build.Tasks.Contract;

type
  /// <summary>Beschriftungen der drei Antworten.</summary>
  TAtlasTaskTrustCaptions = array[TAtlasTaskTrustAnswer] of string;

  /// <summary>Texte der Projektaufgaben für die Shell; jeder Aufruf nimmt die eingestellte Sprache.</summary>
  IAtlasTaskTexts = interface
    ['{0F6D3B81-94E2-4C57-B2A8-5C7E19F04D63}']
    /// <summary>Texte des Registers „Atlas-Aufgaben“.</summary>
    function Output: TAtlasTaskOutputTexts;
    /// <summary>Überschrift der Frage nach der Zustimmung (F-13).</summary>
    function TrustTitle: string;
    /// <summary>Frage nach der Zustimmung für ATask mit Name, Auslöser AKind, Befehl, Argumenten und Arbeitsordner.
    /// </summary>
    function TrustQuestion(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): string;
    /// <summary>Beschriftungen der Antworten auf die Frage nach der Zustimmung.</summary>
    function TrustCaptions: TAtlasTaskTrustCaptions;
    /// <summary>Auslöser eines Laufs nach dem Speichern von AFiles: „nach Speichern von A.pas“.</summary>
    function SaveTrigger(const AFiles: TArray<string>): string;
    /// <summary>Kurzes Ergebnis des Laufs ARun („bestanden 14:03“).</summary>
    function LastResult(const ARun: TAtlasTaskRun): string;
    /// <summary>Grund, wenn die Projektaufgaben ausgeschaltet sind.</summary>
    function TasksOff: string;
  end;

implementation

end.
