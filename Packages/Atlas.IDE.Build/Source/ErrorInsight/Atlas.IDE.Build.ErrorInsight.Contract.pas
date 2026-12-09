unit Atlas.IDE.Build.ErrorInsight.Contract;

// Vertrag des Vergleichs mit der Error Insight (#567): die Dienste, die die Shell dem Hosting reicht. Das Hosting
// kennt weder die Open Tools API noch die Registry der IDE; alles, was die IDE betrifft, kommt über diese
// Methodenreferenzen herein (Fehler der Error Insight lesen, springen, Statusfeld, Error Insight schalten,
// Einstellungen). Nur Werte und benannte Methodenreferenzen, keine Klassen.

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Insight;

type
  /// <summary>Anlass des Dialogs: Liste auf Abruf, einmaliges Angebot oder Fehler der Error Insight nicht lesbar.
  /// </summary>
  TAtlasInsightMode = (List, Offer, Unreadable);

  /// <summary>Fehler der Error Insight in den offenen Dateien des Projekts AProject (Datei des .dproj); False, wenn die
  /// IDE sie nicht liefert (Quelle abgeschaltet, Modul fehlt, Abruf zu langsam).</summary>
  TAtlasInsightReader = reference to function(const AProject: string;
    out AErrors: TArray<TAtlasInsightError>): Boolean;

  /// <summary>Im Editor zur Stelle springen; Zeile und Spalte 1-basiert.</summary>
  TAtlasInsightJump = reference to procedure(const AFileName: string; ALine, AColumn: Integer);

  /// <summary>Feld in der Statusleiste setzen; ein leerer Text entfernt es.</summary>
  TAtlasInsightStatus = reference to procedure(const AText, AHint: string);

  /// <summary>Error Insight der IDE schalten (True = an); True, wenn der Wert geschrieben wurde. Wirkt nach dem
  /// nächsten Start der IDE.</summary>
  TAtlasInsightSwitch = reference to function(AEnabled: Boolean): Boolean;

  /// <summary>Ein Compilerlauf ist beendet; ASucceeded ist das Ergebnis des Compilers.</summary>
  TAtlasInsightFinishedSink = reference to procedure(const AMessages: TArray<TAtlasCompilerMessage>;
    const AProject: TAtlasCompileProject; ASucceeded: Boolean);

  TAtlasErrorInsightServices = record
    Read: TAtlasInsightReader;
    Jump: TAtlasInsightJump;
    ShowStatus: TAtlasInsightStatus;
    /// <summary>Ist Error Insight der IDE nach dem Wert in der Registry an?</summary>
    InsightOn: TFunc<Boolean>;
    SetInsight: TAtlasInsightSwitch;
    /// <summary>Einstellung build.errorInsightCheck.</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Hat Atlas das Umschalten schon einmal angeboten?</summary>
    Offered: TFunc<Boolean>;
    /// <summary>Das Angebot ist gemacht; merken (Zustand build.errorInsightOffered).</summary>
    MarkOffered: TProc;
    /// <summary>Datei des aktiven Projekts der IDE; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>Meldung in der Meldungsansicht der IDE.</summary>
    Message: TProc<string>;
  end;

implementation

end.
