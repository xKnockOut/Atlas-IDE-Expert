/// <summary>Räumt Randmarken ab, sobald die IDE ihre Datei gespeichert hat.</summary>
/// <remarks>
/// Setzt IAtlasFollowsSaves aus Base für die Marken des Features Access (IAtlasEditMarks, #2616) um. Welches Speichern
/// zählt, entscheiden die Marken; das eigene Speichern des Eingangs lässt sie stehen. Gezeichnet werden sie von
/// Atlas.IDE.Assistants.Shell.EditMarks. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Assistants.Adapters.EditMarkSaves;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Assistants.Access.Contract.EditMarks;

type
  /// <summary>Gibt das Speichern einer Datei an die Marken weiter.</summary>
  TAtlasEditMarkSaves = class(TInterfacedObject, IAtlasFollowsSaves)
  private
    /// <summary>Marken aller Dateien.</summary>
    FMarks: IAtlasEditMarks;
    /// <summary>Zeichnet den Editor neu.</summary>
    FRedraw: TProc;
  public
    /// <summary>ARedraw läuft, wenn die Marken einer Datei durch das Speichern verschwunden sind.</summary>
    constructor Create(const AMarks: IAtlasEditMarks; const ARedraw: TProc);
    /// <inheritdoc/>
    procedure FileSaved(const AFileName: string);
  end;

implementation

{ TAtlasEditMarkSaves }

constructor TAtlasEditMarkSaves.Create(const AMarks: IAtlasEditMarks; const ARedraw: TProc);
begin
  inherited Create;
  FMarks := AMarks;
  FRedraw := ARedraw;
end;

procedure TAtlasEditMarkSaves.FileSaved(const AFileName: string);
begin
  if not FMarks.HasMarks(AFileName) then
  begin
    Exit;
  end;
  FMarks.Saved(AFileName);
  if not FMarks.HasMarks(AFileName) then
  begin
    FRedraw();
  end;
end;

end.
