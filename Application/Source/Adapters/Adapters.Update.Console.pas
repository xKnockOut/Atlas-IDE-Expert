/// <summary>Konsole von AtlasUpdate für die Erstinstallation und das Protokoll.</summary>
/// <remarks>
/// Host-Adapter für IUpdateConsole (Update.Contract): Ausgaben gehen nach stderr, stdout bleibt frei; Eingaben kommen
/// von der Standardeingabe.</remarks>
unit Adapters.Update.Console;

interface

uses
  Update.Contract;

type
  /// <summary>IUpdateConsole über stderr und die Standardeingabe.</summary>
  TUpdateConsole = class(TInterfacedObject, IUpdateConsole)
  public
    /// <inheritdoc/>
    procedure Say(const AText: string);
    /// <inheritdoc/>
    function Ask(const APrompt: string): string;
  end;

implementation

uses
  System.SysUtils;

{ TUpdateConsole }

procedure TUpdateConsole.Say(const AText: string);
begin
  Writeln(ErrOutput, AText);
end;

function TUpdateConsole.Ask(const APrompt: string): string;
begin
  Write(ErrOutput, APrompt);
  Readln(Result);
  Result := Result.Trim;
end;

end.
