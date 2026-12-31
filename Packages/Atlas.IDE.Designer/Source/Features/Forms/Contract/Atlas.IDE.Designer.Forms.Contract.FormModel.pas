/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.FormModel: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.FormModel (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.FormModel;

interface

type
  /// <summary>Gespeicherte Eigenschaft: Pfad wie in der Datei und Wert als DFM-Text.</summary>
  TAtlasFormValue = record
    Path: string;
    Value: string;
    /// <summary>Wert AValue der Eigenschaft APath.</summary>
    class function Create(const APath, AValue: string): TAtlasFormValue; static;
    /// <summary>„Font.Name = 'Tahoma'“.</summary>
    function Text: string;
  end;

  TAtlasFormObject = record
    Name: string;
    TypeName: string;
    /// <summary>Name des umschließenden Objekts im Text; '' beim Formular selbst.</summary>
    OwnerName: string;
    /// <summary>Tiefe im Text: 0 = Formular, 1 = direkt darin.</summary>
    Depth: Integer;
    Values: TArray<TAtlasFormValue>;
    /// <summary>Path = Ereignis (OnClick), Value = Handler.</summary>
    Events: TArray<TAtlasFormValue>;
    /// <summary>Wert zu APath ohne Groß-/Kleinschreibung; False ohne ihn.</summary>
    function ValueOf(const APath: string; out AValue: string): Boolean;
  end;

  /// <summary>Logik von TAtlasFormModel für das Hosting.</summary>
  IAtlasFormModel = interface
    /// <summary>Objekte des Formulartexts in Textreihenfolge, das Formular zuerst.</summary>
    ['{5ACA3DC3-874C-4361-A426-A8A85509E0DB}']
    function Parse(const AText: string): TArray<TAtlasFormObject>;
    /// <summary>Index des Objekts AName ohne Groß-/Kleinschreibung; -1 ohne es.</summary>
    function IndexOf(const AObjects: TArray<TAtlasFormObject>; const AName: string): Integer;
  end;

implementation

uses
  System.SysUtils;


{ TAtlasFormValue }

class function TAtlasFormValue.Create(const APath, AValue: string): TAtlasFormValue;
begin
  Result.Path := APath;
  Result.Value := AValue;
end;

function TAtlasFormValue.Text: string;
begin
  Result := Path + ' = ' + Value;
end;

{ TAtlasFormObject }

function TAtlasFormObject.ValueOf(const APath: string; out AValue: string): Boolean;
var
  mValue: TAtlasFormValue;
begin
  AValue := '';
  for mValue in Values do
  begin
    if SameText(mValue.Path, APath) then
    begin
      AValue := mValue.Value;
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
