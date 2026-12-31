/// <summary>Vertrag des Features Update: Erstinstallation, die Befehle prepare und apply und die Konsole, über die sie
/// fragen.</summary>
/// <remarks>
/// Hosted-Feature Update von AtlasUpdate.exe (#1519). IUpdateInstaller setzt Update.Providers.Installer um,
/// IUpdateRuns Update.Providers.Runs; die Konsole gibt der Host hinein (Adapters.Update.Console). Die Shell erzeugt
/// alle drei.</remarks>
unit Update.Contract;

interface

uses
  Atlas.Common.Updates.Contract;

type
  /// <summary>Update-System mit allen Adaptern; ALogFile '' = nur Konsole (die Shell setzt es zusammen).</summary>
  TUpdateSystemFactory = reference to function(const ALogFile: string): TUpdateSystem;

  /// <summary>Konsole des Benutzers.</summary>
  IUpdateConsole = interface
    ['{0B6E8D52-7C14-4F3A-9A61-D25F8E3C7B40}']
    /// <summary>Zeile AText ausgeben.</summary>
    procedure Say(const AText: string);
    /// <summary>APrompt ohne Zeilenende ausgeben und die Eingabe ohne Leerraum am Rand liefern.</summary>
    function Ask(const APrompt: string): string;
  end;

  /// <summary>Was der Host den Befehlen von AtlasUpdate mitgibt.</summary>
  TUpdateHostAccess = record
    NewSystem: TUpdateSystemFactory;
    Console: IUpdateConsole;
    /// <summary>Pfad der laufenden AtlasUpdate.exe.</summary>
    ProgramFile: string;
  end;

  /// <summary>Erstinstallation aus dem entpackten Release-Paket.</summary>
  IUpdateInstaller = interface
    ['{C4A19F37-2E85-4D6B-8B0C-61F7D93A5E28}']
    /// <summary>Führt den Dialog und installiert; Exit-Code 0 Erfolg, 1 Fehler.</summary>
    function Run: Integer;
  end;

  /// <summary>Update aus dem Plugin in zwei Schritten: vorbereiten in der laufenden IDE, einspielen nach ihrem
  /// Ende.</summary>
  IUpdateRuns = interface
    ['{5D0E7B1A-93C6-4E28-A7F4-18B2C6D05E93}']
    /// <summary>Update laden und prüfen; der Stand steht danach in state.json. Exit-Code 0 Erfolg, 1 Fehler.
    /// </summary>
    function Prepare: Integer;
    /// <summary>Vorbereitetes Update einspielen; das Ergebnis steht danach in result.json. Exit-Code 0 Erfolg,
    /// 1 Fehler.</summary>
    function Apply: Integer;
  end;

implementation

end.
