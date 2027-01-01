/// <summary>Setzt die Befehle von „Zeilen verschieben und duplizieren“ aus dem Hosting zusammen.</summary>
/// <remarks>Für #634; Install legt das Hosting an, Uninstall gibt es frei. Die Befehle setzt die Shell.</remarks>
unit Atlas.IDE.Editor.LineMove.Composition;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.LineMove,
  Atlas.IDE.Editor.LineMove.Contract,
  Atlas.IDE.Editor.LineMove.Hosting.Editor;

type
  /// <summary>Zusammensetzung des Features.</summary>
  TAtlasLineMoveComposition = record
  private class var
    FMove: TAtlasIdeLineMove;
  private
    /// <summary>AKind im oberen Editor ausführen; ohne Install nichts.</summary>
    class procedure Run(AKind: TAtlasLineMoveKind); static;
  public
    /// <summary>Befehle des Hostings; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasLineMoveActions; static;
    /// <summary>Hosting anmelden (AWarning: Meldung ohne Nachbarmethode).</summary>
    class procedure Install(const AWarning: TProc<string>); static;
    /// <summary>Hosting abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

{ TAtlasLineMoveComposition }

class procedure TAtlasLineMoveComposition.Run(AKind: TAtlasLineMoveKind);
begin
  if FMove <> nil then
  begin
    FMove.Run(AKind);
  end;
end;

class function TAtlasLineMoveComposition.Actions: TAtlasLineMoveActions;
begin
  Result := Default(TAtlasLineMoveActions);
  Result.MoveUp :=
    procedure
    begin
      Run(TAtlasLineMoveKind.MoveUp);
    end;
  Result.MoveDown :=
    procedure
    begin
      Run(TAtlasLineMoveKind.MoveDown);
    end;
  Result.DuplicateUp :=
    procedure
    begin
      Run(TAtlasLineMoveKind.DuplicateUp);
    end;
  Result.DuplicateDown :=
    procedure
    begin
      Run(TAtlasLineMoveKind.DuplicateDown);
    end;
end;

class procedure TAtlasLineMoveComposition.Install(const AWarning: TProc<string>);
begin
  FreeAndNil(FMove);
  FMove := TAtlasIdeLineMove.Create(AWarning);
end;

class procedure TAtlasLineMoveComposition.Uninstall;
begin
  FreeAndNil(FMove);
end;

end.
