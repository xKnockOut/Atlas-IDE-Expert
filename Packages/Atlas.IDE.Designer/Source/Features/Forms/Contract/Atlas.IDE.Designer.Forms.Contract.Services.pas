/// <summary>Vertrag für Dienste, die die Shell dem Hosting des Features Forms reicht (#3093): der Leerlauf-Wächter des
/// Compilers.</summary>
/// <remarks>Ihn erfüllt Atlas.IDE.Designer.Adapters.IdleGate; die Shell reicht ihn herein.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Services;

interface

uses
  System.SysUtils;

type
  /// <summary>Führt Aufträge aus, sobald kein Compile läuft und Ruhe ist (Fehler meldet die Shell unter dem
  /// Feature der Designer-Leiste).</summary>
  IAtlasDesignerIdleGate = interface
    ['{147C35F1-1053-4D5B-9F2E-35D28441A069}']
    /// <summary>AProc ausführen, sobald Ruhe ist (im Hauptthread).</summary>
    procedure Run(const AProc: TProc);
    /// <summary>Jetzt Ruhe: kein Compile aktiv und kein Fortschritts- oder modaler Dialog offen.</summary>
    function Idle: Boolean;
  end;

implementation

end.
