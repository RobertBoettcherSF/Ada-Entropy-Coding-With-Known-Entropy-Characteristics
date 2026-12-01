package body Entropy_Encoding is

   function Calculate_Frequencies (Text : String) return Frequency_Map is
      Result : Frequency_Map := [others => 0];
   begin
      if Text'Length = 0 then
         raise Empty_Input_Error with "empty input text";
      end if;
      for C of Text loop
         Result (C) := Result (C) + 1;
      end loop;
      return Result;
   end Calculate_Frequencies;

   -- Symbols with a non-zero frequency, collected into an array
   type Symbol_Array is array (Positive range <>) of Character;

   function Count_Symbols (Freqs : Frequency_Map) return Natural is
      N : Natural := 0;
   begin
      for C in Character loop
         if Freqs (C) > 0 then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Count_Symbols;

   ----------------------
   -- Shannon-Fano --
   ----------------------

   function Generate_Shannon_Fano (Freqs : Frequency_Map) return Dictionary is
      N    : constant Natural := Count_Symbols (Freqs);
      Dict : Dictionary;
   begin
      if N = 0 then
         raise Empty_Input_Error with "no symbols with non-zero frequency";
      end if;

      declare
         Syms : Symbol_Array (1 .. N);
         K    : Natural := 0;

         procedure Split (Low, High : Positive) is
            Total, Left_Sum : Long_Long_Integer := 0;
            Best_Diff       : Long_Long_Integer := Long_Long_Integer'Last;
            Cut             : Positive := Low;
         begin
            if Low = High then
               return;
            end if;
            for I in Low .. High loop
               Total := Total + Long_Long_Integer (Freqs (Syms (I)));
            end loop;
            -- Choose the cut after position I that makes both halves as even as possible
            for I in Low .. High - 1 loop
               Left_Sum := Left_Sum + Long_Long_Integer (Freqs (Syms (I)));
               declare
                  Diff : constant Long_Long_Integer := abs (Total - 2 * Left_Sum);
               begin
                  if Diff < Best_Diff then
                     Best_Diff := Diff;
                     Cut := I;
                  end if;
               end;
            end loop;
            for I in Low .. Cut loop
               Append (Dict (Syms (I)).Code, '0');
            end loop;
            for I in Cut + 1 .. High loop
               Append (Dict (Syms (I)).Code, '1');
            end loop;
            Split (Low, Cut);
            Split (Cut + 1, High);
         end Split;
      begin
         for C in Character loop
            if Freqs (C) > 0 then
               K := K + 1;
               Syms (K) := C;
            end if;
         end loop;

         -- Insertion sort: descending frequency, ties by character code
         for I in Syms'First + 1 .. Syms'Last loop
            declare
               X : constant Character := Syms (I);
               J : Integer := I - 1;
            begin
               while J >= Syms'First
                 and then (Freqs (Syms (J)) < Freqs (X)
                           or else (Freqs (Syms (J)) = Freqs (X) and then Syms (J) > X))
               loop
                  Syms (J + 1) := Syms (J);
                  J := J - 1;
               end loop;
               Syms (J + 1) := X;
            end;
         end loop;

         for S of Syms loop
            Dict (S).Is_Valid := True;
         end loop;
         if N = 1 then
            Dict (Syms (1)).Code := To_Unbounded_String ("0");
         else
            Split (1, N);
         end if;
      end;
      return Dict;
   end Generate_Shannon_Fano;

   -------------
   -- Huffman --
   -------------

   function Generate_Huffman (Freqs : Frequency_Map) return Dictionary is
      N    : constant Natural := Count_Symbols (Freqs);
      Dict : Dictionary;
   begin
      if N = 0 then
         raise Empty_Input_Error with "no symbols with non-zero frequency";
      end if;

      declare
         type Node is record
            Weight : Long_Long_Integer;
            Left   : Natural := 0;
            Right  : Natural := 0;
            Sym    : Character := Character'First;
            Alive  : Boolean := False;
         end record;

         Nodes : array (1 .. 2 * N - 1) of Node;
         Count : Natural := 0;

         procedure Assign (Index : Positive; Prefix : Unbounded_String) is
         begin
            if Nodes (Index).Left = 0 then
               Dict (Nodes (Index).Sym).Is_Valid := True;
               if Length (Prefix) = 0 then
                  Dict (Nodes (Index).Sym).Code := To_Unbounded_String ("0");
               else
                  Dict (Nodes (Index).Sym).Code := Prefix;
               end if;
            else
               Assign (Nodes (Index).Left, Prefix & '0');
               Assign (Nodes (Index).Right, Prefix & '1');
            end if;
         end Assign;

         function Pick_Smallest return Positive is
            Best : Natural := 0;
         begin
            for I in 1 .. Count loop
               if Nodes (I).Alive
                 and then (Best = 0 or else Nodes (I).Weight < Nodes (Best).Weight)
               then
                  Best := I;
               end if;
            end loop;
            return Best;
         end Pick_Smallest;
      begin
         for C in Character loop
            if Freqs (C) > 0 then
               Count := Count + 1;
               Nodes (Count) := (Weight => Long_Long_Integer (Freqs (C)),
                                 Left | Right => 0, Sym => C, Alive => True);
            end if;
         end loop;

         for Merge in 1 .. N - 1 loop
            declare
               A : constant Positive := Pick_Smallest;
            begin
               Nodes (A).Alive := False;
               declare
                  B : constant Positive := Pick_Smallest;
               begin
                  Nodes (B).Alive := False;
                  Count := Count + 1;
                  Nodes (Count) := (Weight => Nodes (A).Weight + Nodes (B).Weight,
                                    Left => A, Right => B,
                                    Sym => Character'First, Alive => True);
               end;
            end;
         end loop;

         Assign (Count, Null_Unbounded_String);
      end;
      return Dict;
   end Generate_Huffman;

   ------------
   -- Encode --
   ------------

   function Encode (Text : String; Dict : Dictionary) return String is
      Result : Unbounded_String;
   begin
      for C of Text loop
         if not Dict (C).Is_Valid then
            raise Invalid_Data_Error with "symbol not present in dictionary";
         end if;
         Append (Result, Dict (C).Code);
      end loop;
      return To_String (Result);
   end Encode;

end Entropy_Encoding;
