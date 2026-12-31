/// <summary>Vertrag des Features Update: Erstinstallation und die Konsole, über die sie fragt.</summary>
/// <remarks>
/// Hosted-Feature Update von AtlasUpdate.exe (#1519). IUpdateInstaller setzt Update.Providers.Installer um, die
/// Konsole gibt der Host hinein (Adapters.Update.Console); die Shell erzeugt beide.</remarks>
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

  /// <summary>Erstinstallation aus dem entpackten Release-Paket.</summary>
  IUpdateInstaller = interface
    ['{C4A19F37-2E85-4D6B-8B0C-61F7D93A5E28}']
    /// <summary>Führt den Dialog und installiert; Exit-Code 0 Erfolg, 1 Fehler.</summary>
    function Run: Integer;
  end;

implementation

end.
