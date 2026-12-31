/// <summary>Contract des Framework-Features Projects: das ausgewertete Delphi-Projekt und die Auflösung von Unit-Namen
/// zu Dateien.</summary>
/// <remarks>
/// Contract des Framework-Features Projects: das ausgewertete Delphi-Projekt
/// (.dproj) und die Auflösung von Unit-Namen zu Dateien.
///
/// Pfade sind absolut. Die Bibliothekspfade der Delphi-Installation liefert
/// ein ILibraryPathProvider; unter Windows liest ihn Atlas.Windows aus der
/// Registry, Tests geben feste Pfade vor.</remarks>
unit Atlas.Common.Projects.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Eine Unit, die im Projekt mit Pfad eingetragen ist (DCCReference bzw. "uses X in 'pfad'").</summary>
  TProjectUnit = record
    Name: string;
    FileName: string;
    /// <summary>Formular aus &lt;Form&gt; des DCCReference bzw. dem Kommentar {frmX} der .dpr; '' ohne.</summary>
    Form: string;
    /// <summary>Zeile des DCCReference in der .dproj, ab 0; setzt nur TDprojReader.</summary>
    Line: Integer;
  end;

  /// <summary>Ausgewertetes Projekt für eine Konfiguration und Plattform.</summary>
  TProjectInfo = record
    /// <summary>Absoluter Pfad der .dproj-Datei.</summary>
    FileName: string;
    /// <summary>Absoluter Pfad der Hauptdatei (.dpr, .dpk); leer, wenn nicht angegeben.</summary>
    MainSource: string;
    Config: string;
    Platform: string;
    /// <summary>Bedingte Symbole (DCC_Define), ohne Duplikate, in Großschreibung.</summary>
    Defines: TArray<string>;
    /// <summary>Herkunft je Symbol aus Defines (#102): "Projekt", "Projekt, Plattform Win64",
    /// "Konfiguration Debug" oder "Konfiguration Debug, Plattform Win64".</summary>
    DefineOrigins: TArray<TPair<string, string>>;
    /// <summary>Ebene der letzten Zuweisung je Eigenschaft der PropertyGroups (#525), z. B. "Projekt" oder
    /// "Konfiguration Debug, Plattform Win64"; Name der Eigenschaft wie in der Datei.</summary>
    PropertyOrigins: TArray<TPair<string, string>>;
    /// <summary>Suchpfade des Projekts (DCC_UnitSearchPath), absolut, vorhandene Reihenfolge.</summary>
    SearchPaths: TArray<string>;
    /// <summary>Unit-Namespaces (DCC_Namespace), z. B. System, Vcl, Winapi.</summary>
    Namespaces: TArray<string>;
    Units: TArray<TProjectUnit>;
    /// <summary>DCCReference auf Packages (.dcp), Name ohne Endung, z. B. rtl, vcl (#3125).</summary>
    PackageReferences: TArray<TProjectUnit>;
    /// <summary>Alle ausgewerteten Eigenschaften als Name=Wert, für Diagnose und spätere Auswertungen.</summary>
    Properties: TArray<TPair<string, string>>;
    /// <summary>Konfigurationen der Datei (BuildConfiguration ohne Base), z. B. Debug, Release (#46).</summary>
    Configs: TArray<string>;
    /// <summary>Aktivierte Plattformen (Platforms/Platform value="True"), z. B. Win32, Win64 (#46).</summary>
    Platforms: TArray<string>;
  end;

  /// <summary>Bibliothekspfade einer Delphi-Installation je Plattform.</summary>
  ILibraryPathProvider = interface
    ['{5B9C3E17-82A4-4D6F-9E01-7A2C4B8D3F65}']
    /// <summary>Suchpfade der Bibliothek (z. B. lib\win64\release), absolut.</summary>
    function LibraryPaths(const APlatform: string): TArray<string>;
    /// <summary>Quellpfade (Browsing Path), z. B. source\rtl\sys, absolut.</summary>
    function BrowsingPaths(const APlatform: string): TArray<string>;
    /// <summary>Werte für $(BDS), $(BDSLIB) usw. als Name=Wert.</summary>
    function Variables: TArray<TPair<string, string>>;
  end;

  EProjectError = class(Exception);

  /// <summary>Eine Datei des Builds: Unit oder Include-Datei.</summary>
  TFingerprintFile = record
    Path: string;
    /// <summary>Hash des Inhalts; '' = fehlt.</summary>
    Hash: string;
    /// <summary>Name der Unit; '' bei einer Include-Datei.</summary>
    UnitName: string;
    /// <summary>Include-Datei: Namen der Units, die sie einbinden.</summary>
    UsedBy: TArray<string>;
  end;

implementation

end.
