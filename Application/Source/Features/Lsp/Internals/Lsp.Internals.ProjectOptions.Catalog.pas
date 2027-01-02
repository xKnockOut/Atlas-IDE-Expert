/// <summary>Katalog der Projektoptionen (#792): Anzeigename, Seite, Typ und Compilerschalter je Eigenschaft der
/// .dproj.</summary>
/// <remarks>
/// Katalog der Projektoptionen (#792): zu jedem Namen einer Eigenschaft der .dproj (DCC_RangeChecking) der Anzeigename
/// in beiden Sprachen, die Seite in den Projektoptionen der IDE, der Typ und, wo es einen gibt, der Compilerschalter
/// ($R, $RANGECHECKS). Die Open Tools API liefert nur Name und Typ einer Option, nie Anzeigename oder Seite; deshalb
/// pflegt Atlas den Katalog selbst, je Delphi-Version (FromBds/ToBds, BDS 23 = Delphi 12, 37 = Delphi 13; 0 = ohne
/// Grenze). Die Warnungen der Seite „Compilermeldungen“ kommen aus TDirectiveNames, damit beide Listen nicht
/// auseinanderlaufen. Eine Option der Datei, die der Katalog nicht kennt, bleibt über Name und Wert auffindbar,
/// nur ohne Seite.
/// Die Seiten tragen die Beschriftungen der IDE; die Seitenwahl im Baum der Projektoptionen sucht den Knoten
/// ohne Unterschied der Groß-/Kleinschreibung und nimmt auch einen Knoten, der mit der Beschriftung beginnt.</remarks>
unit Lsp.Internals.ProjectOptions.Catalog;

interface

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts;

type
  {$SCOPEDENUMS ON}
  /// <summary>Seite in den Projektoptionen der IDE.</summary>
  TProjectOptionPage = (Compiling, CompilerMessages, Linking, OutputCpp, Directories, VersionInfo, Application,
    RuntimePackages, Debugger);
  /// <summary>Art des Werts: Schalter, Zahl, Text, Auswahl, Liste (mit ";"), Pfad.</summary>
  TProjectOptionKind = (Flag, Number, Text, Choice, List, Path);
  {$SCOPEDENUMS OFF}

  TProjectOptionInfo = record
    /// <summary>Name der Eigenschaft in der .dproj.</summary>
    Name: string;
    Display: TAtlasText;
    Page: TProjectOptionPage;
    Kind: TProjectOptionKind;
    /// <summary>Kurzname des Compilerschalters ("R"), "HINTS" bzw. "WARNINGS"; '' ohne Schalter.</summary>
    Switch: string;
    /// <summary>Langer Name ("RANGECHECKS"); '' ohne.</summary>
    LongSwitch: string;
    /// <summary>Erste BDS-Hauptversion mit der Option; 0 = von Anfang an.</summary>
    FromBds: Integer;
    /// <summary>Letzte BDS-Hauptversion mit der Option; 0 = bis heute.</summary>
    ToBds: Integer;
    /// <summary>Gibt es die Option in ABds (Hauptversion, 0 = unbekannt: ja)?</summary>
    function AppliesTo(ABds: Integer): Boolean;
    /// <summary>Anzeigename in ALanguage.</summary>
    function DisplayIn(ALanguage: TTextLanguage): string;
  end;

  TProjectOptionInfos = TArray<TProjectOptionInfo>;

  TProjectOptionCatalog = class
  public
    /// <summary>Alle Einträge: die gepflegten, dann die Warnungen; jeder Aufruf baut die Liste neu.</summary>
    class function Entries: TProjectOptionInfos; static;
    /// <summary>Eintrag zu AName (ohne Unterschied der Groß-/Kleinschreibung).</summary>
    class function TryFind(const AName: string; out AInfo: TProjectOptionInfo): Boolean; static;
    /// <summary>Pfad der Seite im Baum: „Erstellen › Delphi-Compiler › Kompilieren“.</summary>
    class function PagePath(APage: TProjectOptionPage; ALanguage: TTextLanguage): string; static;
    /// <summary>Beschriftung der Seite im Baum („Kompilieren“).</summary>
    class function PageLeaf(APage: TProjectOptionPage; ALanguage: TTextLanguage): string; static;
    /// <summary>Beschriftung des Knotens über der Seite („Delphi-Compiler“).</summary>
    class function PageGroup(APage: TProjectOptionPage; ALanguage: TTextLanguage): string; static;
    /// <summary>Kennung des Typs im JSON: flag, number, text, choice, list, path.</summary>
    class function KindName(AKind: TProjectOptionKind): string; static;
    /// <summary>Hauptversion aus "23.0" bzw. "23"; 0 bei leerem oder ungültigem Text.</summary>
    class function BdsMajor(const ABds: string): Integer; static;
  end;

implementation

uses
  Atlas.Common.Pascal.DirectiveNames;

type
  /// <summary>Zeile des gepflegten Katalogs; der Anzeigename steht in der Texttabelle cDisplays.</summary>
  TOptionRow = record
    Name: string;
    Page: TProjectOptionPage;
    Kind: TProjectOptionKind;
    Switch: string;
    LongSwitch: string;
    FromBds: Integer;
    ToBds: Integer;
  end;

const
  /// <summary>Pfad der Seite im Baum der Projektoptionen, in der Reihenfolge von TProjectOptionPage.</summary>
  cPagePaths: array[TProjectOptionPage] of TAtlasText = (
    (De: 'Erstellen › Delphi-Compiler › Kompilieren'; En: 'Building › Delphi Compiler › Compiling'),
    (De: 'Erstellen › Delphi-Compiler › Compilermeldungen';
     En: 'Building › Delphi Compiler › Compiler Messages'),
    (De: 'Erstellen › Delphi-Compiler › Linken'; En: 'Building › Delphi Compiler › Linking'),
    (De: 'Erstellen › Delphi-Compiler › Ausgabe - C/C++'; En: 'Building › Delphi Compiler › Output - C/C++'),
    (De: 'Erstellen › Delphi-Compiler › Verzeichnisse und Bedingungen';
     En: 'Building › Delphi Compiler › Directories and Conditionals'),
    (De: 'Anwendung › Versionsinformationen'; En: 'Application › Version Info'),
    (De: 'Anwendung › Manifest'; En: 'Application › Manifest'),
    (De: 'Packages › Laufzeit-Packages'; En: 'Packages › Runtime Packages'),
    (De: 'Debugger'; En: 'Debugger'));

  /// <summary>Beschriftung des Knotens über der Seite.</summary>
  cPageGroups: array[TProjectOptionPage] of TAtlasText = (
    (De: 'Delphi-Compiler'; En: 'Delphi Compiler'),
    (De: 'Delphi-Compiler'; En: 'Delphi Compiler'),
    (De: 'Delphi-Compiler'; En: 'Delphi Compiler'),
    (De: 'Delphi-Compiler'; En: 'Delphi Compiler'),
    (De: 'Delphi-Compiler'; En: 'Delphi Compiler'),
    (De: 'Anwendung'; En: 'Application'),
    (De: 'Anwendung'; En: 'Application'),
    (De: 'Packages'; En: 'Packages'),
    (De: 'Debugger'; En: 'Debugger'));

  /// <summary>Beschriftung der Seite im Baum.</summary>
  cPageLeaves: array[TProjectOptionPage] of TAtlasText = (
    (De: 'Kompilieren'; En: 'Compiling'),
    (De: 'Compilermeldungen'; En: 'Compiler Messages'),
    (De: 'Linken'; En: 'Linking'),
    (De: 'Ausgabe - C/C++'; En: 'Output - C/C++'),
    (De: 'Verzeichnisse und Bedingungen'; En: 'Directories and Conditionals'),
    (De: 'Versionsinformationen'; En: 'Version Info'),
    (De: 'Manifest'; En: 'Manifest'),
    (De: 'Laufzeit-Packages'; En: 'Runtime Packages'),
    (De: 'Debugger'; En: 'Debugger'));

  cKindNames: array[TProjectOptionKind] of string = ('flag', 'number', 'text', 'choice', 'list', 'path');

  /// <summary>Ab Delphi 10.4 schreibt die IDE den DPI-Modus der Anwendung.</summary>
  cDelphi104 = 21;

  cOptions: array[0..60] of TOptionRow = (
    (Name: 'DCC_Optimize'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Flag;
     Switch: 'O'; LongSwitch: 'OPTIMIZATION'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_GenerateStackFrames'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Flag;
     Switch: 'W'; LongSwitch: 'STACKFRAMES'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_IntegerOverflowCheck'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Flag;
     Switch: 'Q'; LongSwitch: 'OVERFLOWCHECKS'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_RangeChecking'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Flag;
     Switch: 'R'; LongSwitch: 'RANGECHECKS'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_IOChecking'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Flag;
     Switch: 'I'; LongSwitch: 'IOCHECKS'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_AssertionsAtRuntime'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Flag;
     Switch: 'C'; LongSwitch: 'ASSERTIONS'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_Alignment'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Choice;
     Switch: 'A'; LongSwitch: 'ALIGN'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_MinimumEnumSize'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Choice;
     Switch: 'Z'; LongSwitch: 'MINENUMSIZE'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_WriteableConstants'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Flag;
     Switch: 'J'; LongSwitch: 'WRITEABLECONST'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_LocalDebugSymbols'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Flag;
     Switch: 'L'; LongSwitch: 'LOCALSYMBOLS'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_DebugInformation'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Choice;
     Switch: 'D'; LongSwitch: 'DEBUGINFO'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_SymbolReferenceInfo'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Choice;
     Switch: 'Y'; LongSwitch: 'REFERENCEINFO'; FromBds: 0; ToBds: 0),
    (Name: 'DCC_DebugDCUs'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_CodePage'; Page: TProjectOptionPage.Compiling; Kind: TProjectOptionKind.Number;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_Hints'; Page: TProjectOptionPage.CompilerMessages; Kind: TProjectOptionKind.Flag;
     Switch: 'HINTS'; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_Warnings'; Page: TProjectOptionPage.CompilerMessages; Kind: TProjectOptionKind.Flag;
     Switch: 'WARNINGS'; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_MapFile'; Page: TProjectOptionPage.Linking; Kind: TProjectOptionKind.Choice;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_ImageBase'; Page: TProjectOptionPage.Linking; Kind: TProjectOptionKind.Number;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_MinStackSize'; Page: TProjectOptionPage.Linking; Kind: TProjectOptionKind.Number;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_MaxStackSize'; Page: TProjectOptionPage.Linking; Kind: TProjectOptionKind.Number;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_ConsoleTarget'; Page: TProjectOptionPage.Linking; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_RemoteDebug'; Page: TProjectOptionPage.Linking; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_DebugInfoInExe'; Page: TProjectOptionPage.Linking; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_CBuilderOutput'; Page: TProjectOptionPage.OutputCpp; Kind: TProjectOptionKind.Choice;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_HppOutput'; Page: TProjectOptionPage.OutputCpp; Kind: TProjectOptionKind.Path;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_ObjOutput'; Page: TProjectOptionPage.OutputCpp; Kind: TProjectOptionKind.Path;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_ExeOutput'; Page: TProjectOptionPage.Directories; Kind: TProjectOptionKind.Path;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_DcuOutput'; Page: TProjectOptionPage.Directories; Kind: TProjectOptionKind.Path;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_BplOutput'; Page: TProjectOptionPage.Directories; Kind: TProjectOptionKind.Path;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_DcpOutput'; Page: TProjectOptionPage.Directories; Kind: TProjectOptionKind.Path;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_UnitSearchPath'; Page: TProjectOptionPage.Directories; Kind: TProjectOptionKind.List;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_IncludePath'; Page: TProjectOptionPage.Directories; Kind: TProjectOptionKind.List;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_ResourcePath'; Page: TProjectOptionPage.Directories; Kind: TProjectOptionKind.List;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_ObjPath'; Page: TProjectOptionPage.Directories; Kind: TProjectOptionKind.List;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_Define'; Page: TProjectOptionPage.Directories; Kind: TProjectOptionKind.List;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_Namespace'; Page: TProjectOptionPage.Directories; Kind: TProjectOptionKind.List;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_UnitAlias'; Page: TProjectOptionPage.Directories; Kind: TProjectOptionKind.List;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_IncludeVerInfo'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_AutoGenVersion'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_AutoIncVersion'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_MajorVer'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Number;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_MinorVer'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Number;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_Release'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Number;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_Build'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Number;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_Locale'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Number;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_Keys'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.List;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_Debug'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_PreRelease'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_Special'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'VerInfo_Private'; Page: TProjectOptionPage.VersionInfo; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'Manifest_File'; Page: TProjectOptionPage.Application; Kind: TProjectOptionKind.Path;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'Icon_MainIcon'; Page: TProjectOptionPage.Application; Kind: TProjectOptionKind.Path;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'AppDPIAwarenessMode'; Page: TProjectOptionPage.Application; Kind: TProjectOptionKind.Choice;
     Switch: ''; LongSwitch: ''; FromBds: cDelphi104; ToBds: 0),
    (Name: 'AppEnableRuntimeThemes'; Page: TProjectOptionPage.Application; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'AppEnableHighDPI'; Page: TProjectOptionPage.Application; Kind: TProjectOptionKind.Flag;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'DCC_UsePackage'; Page: TProjectOptionPage.RuntimePackages; Kind: TProjectOptionKind.List;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'Debugger_RunParams'; Page: TProjectOptionPage.Debugger; Kind: TProjectOptionKind.Text;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'Debugger_HostApplication'; Page: TProjectOptionPage.Debugger; Kind: TProjectOptionKind.Path;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'Debugger_DebugSourcePath'; Page: TProjectOptionPage.Debugger; Kind: TProjectOptionKind.List;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'Debugger_CWD'; Page: TProjectOptionPage.Debugger; Kind: TProjectOptionKind.Path;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0),
    (Name: 'Debugger_EnvVars'; Page: TProjectOptionPage.Debugger; Kind: TProjectOptionKind.List;
     Switch: ''; LongSwitch: ''; FromBds: 0; ToBds: 0));

  /// <summary>Anzeigenamen, je Eintrag von cOptions in derselben Reihenfolge.</summary>
  cDisplays: array[0..60] of TAtlasText = (
    (De: 'Optimierung'; En: 'Optimization'),
    (De: 'Stack-Frames'; En: 'Stack frames'),
    (De: 'Überlaufprüfung'; En: 'Overflow checking'),
    (De: 'Bereichsprüfung'; En: 'Range checking'),
    (De: 'E/A-Prüfung'; En: 'I/O checking'),
    (De: 'Assertions'; En: 'Assertions'),
    (De: 'Ausrichtung der Record-Felder'; En: 'Record field alignment'),
    (De: 'Minimale Größe von Aufzählungen'; En: 'Minimum enum size'),
    (De: 'Zuweisbare typisierte Konstanten'; En: 'Assignable typed constants'),
    (De: 'Lokale Symbole'; En: 'Local symbols'),
    (De: 'Debug-Informationen'; En: 'Debug information'),
    (De: 'Verweisinformationen'; En: 'Reference info'),
    (De: 'Debug-DCUs verwenden'; En: 'Use debug DCUs'),
    (De: 'Codepage'; En: 'Code page'),
    (De: 'Hinweise'; En: 'Hints'),
    (De: 'Warnungen'; En: 'Warnings'),
    (De: 'Map-Datei'; En: 'Map file'),
    (De: 'Image-Basisadresse'; En: 'Image base'),
    (De: 'Minimale Stackgröße'; En: 'Minimum stack size'),
    (De: 'Maximale Stackgröße'; En: 'Maximum stack size'),
    (De: 'Konsolenanwendung erzeugen'; En: 'Generate console application'),
    (De: 'Remote-Debug-Symbole einbinden'; En: 'Include remote debug symbols'),
    (De: 'Debug-Informationen im Programm'; En: 'Debug information in the EXE'),
    (De: 'C/C++-Dateien erzeugen'; En: 'C/C++ output file generation'),
    (De: 'HPP-Ausgabeverzeichnis'; En: 'HPP output directory'),
    (De: 'OBJ-Ausgabeverzeichnis'; En: 'OBJ output directory'),
    (De: 'Ausgabeverzeichnis'; En: 'Output directory'),
    (De: 'Ausgabeverzeichnis für Units (DCU)'; En: 'Unit output directory'),
    (De: 'Ausgabeverzeichnis für Packages'; En: 'Package output directory'),
    (De: 'Ausgabeverzeichnis für DCP'; En: 'DCP output directory'),
    (De: 'Suchpfad'; En: 'Search path'),
    (De: 'Include-Pfad'; En: 'Include path'),
    (De: 'Ressourcenpfad'; En: 'Resource path'),
    (De: 'Objektpfad'; En: 'Object path'),
    (De: 'Bedingte Symbole'; En: 'Conditional defines'),
    (De: 'Unit-Bereichsnamen'; En: 'Unit scope names'),
    (De: 'Unit-Aliase'; En: 'Unit aliases'),
    (De: 'Versionsinformationen einbinden'; En: 'Include version information in project'),
    (De: 'Build-Nummer automatisch erzeugen'; En: 'Auto generate build number'),
    (De: 'Build-Nummer automatisch erhöhen'; En: 'Auto increment build number'),
    (De: 'Hauptversion'; En: 'Major version'),
    (De: 'Nebenversion'; En: 'Minor version'),
    (De: 'Release'; En: 'Release'),
    (De: 'Build'; En: 'Build'),
    (De: 'Sprache der Versionsinformation'; En: 'Version info locale ID'),
    (De: 'Schlüssel der Versionsinformation'; En: 'Version info keys'),
    (De: 'Debug-Build'; En: 'Debug build'),
    (De: 'Vorabversion'; En: 'Pre-release'),
    (De: 'Spezieller Build'; En: 'Special build'),
    (De: 'Privater Build'; En: 'Private build'),
    (De: 'Manifest-Datei'; En: 'Manifest file'),
    (De: 'Symbol der Anwendung'; En: 'Application icon'),
    (De: 'DPI-Modus der Anwendung'; En: 'Application DPI awareness'),
    (De: 'Laufzeit-Designs aktivieren'; En: 'Enable runtime themes'),
    (De: 'Hohe DPI aktivieren'; En: 'Enable high DPI'),
    (De: 'Laufzeit-Packages'; En: 'Runtime packages'),
    (De: 'Startparameter'; En: 'Parameters'),
    (De: 'Host-Anwendung'; En: 'Host application'),
    (De: 'Quellpfad zum Debuggen'; En: 'Debug source path'),
    (De: 'Arbeitsverzeichnis'; En: 'Working directory'),
    (De: 'Umgebungsvariablen'; En: 'Environment variables'));

  cWarningPrefix = 'DCC_';

{ TProjectOptionInfo }

function TProjectOptionInfo.AppliesTo(ABds: Integer): Boolean;
begin
  Result := (ABds <= 0) or (((FromBds <= 0) or (ABds >= FromBds)) and ((ToBds <= 0) or (ABds <= ToBds)));
end;

function TProjectOptionInfo.DisplayIn(ALanguage: TTextLanguage): string;
begin
  Result := Display.TextIn(ALanguage);
end;

/// <summary>"SYMBOL_DEPRECATED" als „Symbol deprecated“ für die Anzeige.</summary>
function WarningWords(const AId: string): string;
begin
  Result := LowerCase(AId).Replace('_', ' ');
  Result := UpperCase(Copy(Result, 1, 1)) + Copy(Result, 2, MaxInt);
end;

function InfoOf(const ARow: TOptionRow; const ADisplay: TAtlasText): TProjectOptionInfo;
begin
  Result := Default(TProjectOptionInfo);
  Result.Name := ARow.Name;
  Result.Display := ADisplay;
  Result.Page := ARow.Page;
  Result.Kind := ARow.Kind;
  Result.Switch := ARow.Switch;
  Result.LongSwitch := ARow.LongSwitch;
  Result.FromBds := ARow.FromBds;
  Result.ToBds := ARow.ToBds;
end;

function WarningInfo(const AId: string): TProjectOptionInfo;
begin
  Result := Default(TProjectOptionInfo);
  Result.Name := cWarningPrefix + AId;
  Result.Display.De := 'Warnung „' + WarningWords(AId) + '“';
  Result.Display.En := 'Warning "' + WarningWords(AId) + '"';
  Result.Page := TProjectOptionPage.CompilerMessages;
  Result.Kind := TProjectOptionKind.Choice;
  Result.Switch := 'WARN ' + AId;
end;

{ TProjectOptionCatalog }

class function TProjectOptionCatalog.Entries: TProjectOptionInfos;
var
  mIndex: Integer;
  mWarnings: TArray<string>;
begin
  mWarnings := TDirectiveNames.Warnings;
  SetLength(Result, Length(cOptions) + Length(mWarnings));
  for mIndex := 0 to High(cOptions) do
  begin
    Result[mIndex] := InfoOf(cOptions[mIndex], cDisplays[mIndex]);
  end;
  for mIndex := 0 to High(mWarnings) do
  begin
    Result[Length(cOptions) + mIndex] := WarningInfo(mWarnings[mIndex]);
  end;
end;

class function TProjectOptionCatalog.TryFind(const AName: string; out AInfo: TProjectOptionInfo): Boolean;
var
  mInfo: TProjectOptionInfo;
begin
  AInfo := Default(TProjectOptionInfo);
  Result := False;
  for mInfo in Entries do
  begin
    if SameText(mInfo.Name, AName) then
    begin
      AInfo := mInfo;
      Exit(True);
    end;
  end;
end;

class function TProjectOptionCatalog.PagePath(APage: TProjectOptionPage; ALanguage: TTextLanguage): string;
begin
  Result := cPagePaths[APage].TextIn(ALanguage);
end;

class function TProjectOptionCatalog.PageLeaf(APage: TProjectOptionPage; ALanguage: TTextLanguage): string;
begin
  Result := cPageLeaves[APage].TextIn(ALanguage);
end;

class function TProjectOptionCatalog.PageGroup(APage: TProjectOptionPage; ALanguage: TTextLanguage): string;
begin
  Result := cPageGroups[APage].TextIn(ALanguage);
end;

class function TProjectOptionCatalog.KindName(AKind: TProjectOptionKind): string;
begin
  Result := cKindNames[AKind];
end;

class function TProjectOptionCatalog.BdsMajor(const ABds: string): Integer;
var
  mDot: Integer;
begin
  mDot := Pos('.', ABds);
  if mDot = 0 then
  begin
    mDot := Length(ABds) + 1;
  end;
  Result := StrToIntDef(Trim(Copy(ABds, 1, mDot - 1)), 0);
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.ProjectOptions.Catalog.Display', cDisplays);
  TAtlasTextTables.Add('Lsp.Internals.ProjectOptions.Catalog.PagePath', cPagePaths);
  TAtlasTextTables.Add('Lsp.Internals.ProjectOptions.Catalog.PageGroup', cPageGroups);
  TAtlasTextTables.Add('Lsp.Internals.ProjectOptions.Catalog.PageLeaf', cPageLeaves);

end.
