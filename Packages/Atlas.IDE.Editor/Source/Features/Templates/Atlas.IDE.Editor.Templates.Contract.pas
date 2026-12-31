/// <summary>Vertrag der Code-Vorlagen mit Atlas-Platzhaltern: Werte, Ergebnis, Vorlagen und Rechnungen.</summary>
/// <remarks>
/// Vertrag der Code-Vorlagen mit Atlas-Platzhaltern (#2656): Die IDE führt Skripte mit language="atlas" über die
/// Engine von Base aus; das Modul Editor wertet sie aus. Gerechnet wird ohne Fenster und Open Tools API in
/// Atlas.IDE.Editor.Templates.Internals.Expressions (Ausdrücke), .Answer (Abfrage beim Server) und .Builtins
/// (mitgelieferte Vorlagen); Atlas.IDE.Editor.Templates.Providers.Rules stellt das als IAtlasTemplateRules bereit.
/// Die Skripte führt Atlas.IDE.Editor.Templates.Adapters.Scripts aus, den Ort der Schreibmarke
/// (IAtlasTemplatePlace) und die Vorlagen der IDE liefert das Hosting.</remarks>
unit Atlas.IDE.Editor.Templates.Contract;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Base.Foundation.CodeTemplates;

const
  /// <summary>Befehl des Servers: Ort der Schreibmarke, Präfixe der Namensregel und Benutzer.</summary>
  cAtlasTemplateContextCommand = 'atlas.server.templateContext';

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Namens für atlas.prefix (wie die Regel naming-prefix).</summary>
  TAtlasTemplateNameKind = (Local, Field, Parameter, Constant);
{$SCOPEDENUMS OFF}

  /// <summary>Was die Ausdrücke einsetzen können; '' = unbekannt bzw. ohne.</summary>
  TAtlasTemplateValues = record
    /// <summary>Kennung des begonnenen Issues ohne führendes # ("2434", "ATL-12"); '' ohne Modul Tracker.</summary>
    Issue: string;
    IssueTitle: string;
    UnitName: string;
    ClassName: string;
    MethodName: string;
    /// <summary>Klasse unter Test in einer Testunit.</summary>
    TestedClass: string;
    /// <summary>Datum im Format JJJJ-MM-TT.</summary>
    Date: string;
    /// <summary>git config user.name, sonst der Anmeldename.</summary>
    User: string;
    /// <summary>Präfix je Art nach der Namensregel des Projekts; '' = ohne Präfix.</summary>
    Prefixes: array[TAtlasTemplateNameKind] of string;
    /// <summary>Platzhalter der Vorlage mit ihren Werten (atlas.point).</summary>
    Points: TArray<TAtlasCodeTemplatePoint>;
  end;

  /// <summary>Ergebnis eines Skripts.</summary>
  TAtlasTemplateRun = record
    /// <summary>Werte der Platzhalter in der Reihenfolge des Skripts.</summary>
    Points: TArray<TAtlasCodeTemplatePoint>;
    /// <summary>Ausdrücke, die Atlas nicht kennt (Platzhalter bleibt leer); für das Protokoll.</summary>
    Unknown: TArray<string>;
  end;

  /// <summary>Mitgelieferte Vorlage als Datei des Vorlagenordners.</summary>
  TAtlasTemplateFile = record
    /// <summary>Kürzel der Vorlage (atodo, atest, afield).</summary>
    Shortcut: string;
    /// <summary>Dateiname ohne Ordner.</summary>
    FileName: string;
    /// <summary>Inhalt als XML der IDE.</summary>
    Xml: string;
  end;

  /// <summary>Rechnungen der Code-Vorlagen; ohne Fenster und ohne Open Tools API.</summary>
  IAtlasTemplateRules = interface
    ['{2E7C5A91-8B3D-4F06-A1C4-5D9E0B7F3A28}']
    /// <summary>Skript AScript mit den Werten AValues auswerten.</summary>
    function Run(const AScript: string; const AValues: TAtlasTemplateValues): TAtlasTemplateRun;
    /// <summary>Braucht AScript Werte des Servers (Ort, Präfixe, Benutzer)?</summary>
    function NeedsServer(const AScript: string): Boolean;
    /// <summary>[uri, position] für atlas.server.templateContext.</summary>
    function Arguments(const AUri: string; ALine, ACharacter: Integer): string;
    /// <summary>Antwort des Servers in AValues übernehmen; False bei fremder Antwort (AValues bleibt).</summary>
    function ReadAnswer(const AAnswer: TJSONValue; var AValues: TAtlasTemplateValues): Boolean;
    /// <summary>Kennung des Issues ohne führendes #.</summary>
    function IssueKey(const AKey: string): string;
    /// <summary>Mitgelieferte Vorlagen in der Sprache ALanguage ('de' oder 'en') der Beschreibungen.</summary>
    function Builtins(const ALanguage: string): TArray<TAtlasTemplateFile>;
    /// <summary>Gehört die Vorlage mit Skriptsprachen AScriptLanguages zur Liste „Atlas-Vorlage einfügen“?</summary>
    function UsesAtlas(const AScriptLanguages: TArray<string>): Boolean;
  end;

  /// <summary>Ort der Schreibmarke im oberen Editor. Nur im Hauptthread.</summary>
  IAtlasTemplatePlace = interface
    ['{91D6B3E8-4F0C-4A75-8E2B-C7A15F60D924}']
    /// <summary>Trägt Unit, Klasse, Methode, Präfixe und Benutzer in AValues ein; was sich nicht ermitteln lässt,
    /// bleibt leer.</summary>
    procedure Read(var AValues: TAtlasTemplateValues);
  end;

  /// <summary>Begonnenes Issue des aktiven Projekts: Kennung (wie im Tracker) und Titel; False ohne.</summary>
  TAtlasTemplateIssueFunc = reference to function(out AKey, ATitle: string): Boolean;

  /// <summary>Befehle des Features für Palette und Menü; leer (Default), solange das Feature nicht läuft.</summary>
  TAtlasTemplateActions = record
    /// <summary>„Atlas-Vorlage einfügen …“: Auswahl der Vorlagen mit Skript „atlas“, Einfügen an der Schreibmarke.
    /// </summary>
    Insert: TProc;
    /// <summary>Mitgelieferte Vorlagen nach editor.templateScripts.builtins anlegen bzw. entfernen.</summary>
    ApplySettings: TProc;
  end;

implementation

end.
