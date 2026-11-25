let greet name =
  let message = Greeting.message name in
  Gc.full_major ();
  message

let () = Callback.register "opam_greet" greet
