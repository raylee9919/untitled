// Copyright Seong Woo Lee. All Rights Reserved.

#scope_export

Message_Type :: enum {
    QUIT;
}

Message :: struct {
    type: Message_Type;
}

// NOT THREAD SAFE, NOR FAST
post_message :: (m: Message) {
    using gfx_state.mailbox;

    T.lock(*mutex);
    array_add(*messages, m);
    T.unlock(*mutex);
}

gfx_thread_proc :: (thread: *T.Thread) -> s64 {
    start_gfx(thread.data);

    quit := false;
    while !quit {
        draw_frame();

        {
            using gfx_state.mailbox;
            T.lock(*mutex); 
            defer T.unlock(*mutex);
            for messages {
                if it.type == .QUIT  quit = true;
            }
            array_reset_keeping_memory(*messages);
        }

        reset_temporary_storage();
    }

    shutdown_gfx();
    return 0;
}


#scope_module

Mail_Box :: struct {
    messages: [..] Message;
    mutex: T.Mutex;
}

init :: (m: *Mail_Box) {
    // @Todo
    // messages.allocator = ;
    T.init(*m.mutex);
}


#scope_file

T :: #import "Thread";
